local config = require("quire.config")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_diff")
M.ns = ns
M._now = os.time

local active = {}

local function root()
  return config.get().snapshots.dir or (vim.fn.stdpath("data") .. "/quire/snapshots")
end

local function doc_dir(path)
  return root() .. "/" .. vim.fn.sha256(path):sub(1, 16)
end

local function read_file(p)
  local f = io.open(p, "rb")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

local function write_atomic(p, content)
  local tmp = p .. ".tmp"
  local f = assert(io.open(tmp, "wb"))
  f:write(content)
  f:close()
  assert(vim.uv.fs_rename(tmp, p))
end

local function read_index(path)
  local raw = read_file(doc_dir(path) .. "/index.json")
  if raw then
    local ok, data = pcall(vim.json.decode, raw)
    if ok and type(data) == "table" and type(data.entries) == "table" then
      return data
    end
  end
  return { path = path, entries = {} }
end

local function write_index(path, index)
  vim.fn.mkdir(doc_dir(path), "p")
  write_atomic(doc_dir(path) .. "/index.json", vim.json.encode(index))
end

local function buffer_content(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n") .. "\n"
end

local function slug(name)
  local s = name:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
  return s:sub(1, 40)
end

--- Snapshots of a buffer's file, newest first.
function M.list(buf)
  local path = vim.api.nvim_buf_get_name(buf)
  local entries = read_index(path).entries
  local out = {}
  for i = #entries, 1, -1 do
    out[#out + 1] = entries[i]
  end
  return out
end

function M.take(buf, name, kind)
  local path = vim.api.nvim_buf_get_name(buf)
  if path == "" then
    vim.notify("Quire: save the file before taking a snapshot", vim.log.levels.WARN)
    return nil
  end
  local index = read_index(path)
  index.path = path
  local content = buffer_content(buf)
  local newest = index.entries[#index.entries]
  if newest and read_file(doc_dir(path) .. "/" .. newest.file) == content then
    if kind == "named" then
      vim.notify("Quire: no changes since the last snapshot")
    end
    return nil
  end
  local stamp = os.date("%Y%m%d-%H%M%S", M._now()) .. "-" .. slug(name)
  local file, n = stamp .. ".md", 1
  vim.fn.mkdir(doc_dir(path), "p")
  while vim.uv.fs_stat(doc_dir(path) .. "/" .. file) do
    n = n + 1
    file = stamp .. "-" .. n .. ".md"
  end
  write_atomic(doc_dir(path) .. "/" .. file, content)
  local entry = {
    id = file:gsub("%.md$", ""),
    name = name,
    kind = kind,
    time = M._now(),
    words = text.count_words(vim.api.nvim_buf_get_lines(buf, 0, -1, false)),
    file = file,
  }
  index.entries[#index.entries + 1] = entry
  if kind == "auto" then
    local autos = {}
    for i, e in ipairs(index.entries) do
      if e.kind == "auto" then
        autos[#autos + 1] = i
      end
    end
    local excess = #autos - config.get().snapshots.auto_keep
    local drop = {}
    for k = 1, excess do
      local e = index.entries[autos[k]]
      os.remove(doc_dir(path) .. "/" .. e.file)
      drop[autos[k]] = true
    end
    if excess > 0 then
      local kept = {}
      for i, e in ipairs(index.entries) do
        if not drop[i] then
          kept[#kept + 1] = e
        end
      end
      index.entries = kept
    end
  else
    vim.notify("Quire: snapshot '" .. name .. "' saved")
  end
  write_index(path, index)
  return entry
end

function M.attach(buf)
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = vim.api.nvim_create_augroup("quire_snapshots_" .. buf, { clear = true }),
    buffer = buf,
    callback = function()
      local newest_auto
      for _, e in ipairs(M.list(buf)) do
        if e.kind == "auto" then
          newest_auto = e
          break
        end
      end
      if not newest_auto or M._now() - newest_auto.time > config.get().snapshots.auto_interval then
        M.take(buf, os.date("%Y-%m-%d %H:%M", M._now()), "auto")
      end
    end,
  })
end

-- Words and single punctuation marks of a line: { {tok, s, e} }.
local function line_tokens(line)
  local out = {}
  local last = 0
  local function punct(from, to)
    for i = from, to - 1 do
      local c = line:sub(i + 1, i + 1)
      if c:match("%p") then
        out[#out + 1] = { tok = c, s = i, e = i + 1 }
      end
    end
  end
  for _, w in ipairs(text.words(line)) do
    punct(last, w.s)
    out[#out + 1] = { tok = w.word, s = w.s, e = w.e }
    last = w.e
  end
  punct(last, #line)
  return out
end

local function render(buf, entry, announce)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local old_raw = read_file(doc_dir(vim.api.nvim_buf_get_name(buf)) .. "/" .. entry.file)
  if not old_raw then
    vim.notify("Quire: snapshot file is missing", vim.log.levels.ERROR)
    return
  end
  local old = {}
  for _, line in ipairs(vim.split(old_raw, "\n", { plain = true })) do
    for _, t in ipairs(line_tokens(line)) do
      old[#old + 1] = t.tok
    end
  end
  local new, new_strings = {}, {}
  for row, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    for _, t in ipairs(line_tokens(line)) do
      t.row = row - 1
      new[#new + 1] = t
      new_strings[#new_strings + 1] = t.tok
    end
  end
  local hunks = vim.text.diff(
    table.concat(old, "\n") .. "\n",
    table.concat(new_strings, "\n") .. "\n",
    { result_type = "indices" }
  )
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local added, deleted = 0, 0
  for _, h in ipairs(hunks) do
    local a_start, a_count, b_start, b_count = h[1], h[2], h[3], h[4]
    added, deleted = added + b_count, deleted + a_count
    for k = b_start, b_start + b_count - 1 do
      local t = new[k]
      if t then
        vim.api.nvim_buf_set_extmark(buf, ns, t.row, t.s, { end_col = t.e, hl_group = "QuireDiffAdd", priority = 96 })
      end
    end
    if a_count > 0 then
      local gone = table.concat(vim.list_slice(old, a_start, a_start + a_count - 1), " ")
      if b_count > 0 then
        local t = new[b_start]
        vim.api.nvim_buf_set_extmark(buf, ns, t.row, t.s, {
          virt_text = { { "[-" .. gone .. "-] ", "QuireDiffDelete" } }, virt_text_pos = "inline",
        })
      elseif b_start >= 1 and new[b_start] then
        local t = new[b_start]
        vim.api.nvim_buf_set_extmark(buf, ns, t.row, t.e, {
          virt_text = { { " [-" .. gone .. "-]", "QuireDiffDelete" } }, virt_text_pos = "inline",
        })
      else
        vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
          virt_text = { { "[-" .. gone .. "-] ", "QuireDiffDelete" } }, virt_text_pos = "inline",
        })
      end
    end
  end
  if announce then
    vim.notify(string.format("Quire: +%d words, -%d words since %s", added, deleted, entry.name))
  end
end

function M.is_active(buf)
  return active[buf] ~= nil
end

function M.diff(buf, entry)
  active[buf] = entry
  local debounced = view.debounce(300, function()
    if active[buf] then
      render(buf, active[buf], false)
    end
  end)
  vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, {
    group = vim.api.nvim_create_augroup("quire_diff_" .. buf, { clear = true }),
    buffer = buf,
    callback = debounced,
  })
  render(buf, entry, true)
end

function M.diff_off(buf)
  active[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_diff_" .. buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

return M
