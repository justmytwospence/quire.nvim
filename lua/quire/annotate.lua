-- Draws the checks as extmarks, and holds which checks are switched on.
local checks = require("quire.checks")
local config = require("quire.config")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_checks")
M.ns = ns

local saved, loaded = {}, false
local attached = {}
local cache = {}

local GROUP = {}
for _, c in ipairs(checks.CHECKS) do
  GROUP[c.name] = c.group
end
local PRIORITY = { rhythm = 80, sticky = 92, typography = 96 }

function M.state_path()
  return config.get().checks.state_path or (vim.fn.stdpath("data") .. "/quire/checks.json")
end

function M._reset()
  saved, loaded = {}, false
end

local function load_state()
  if loaded then
    return
  end
  loaded = true
  saved = {}
  local f = io.open(M.state_path(), "rb")
  if not f then
    return
  end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.json.decode, raw)
  if ok and type(data) == "table" and type(data.enabled) == "table" then
    for name, v in pairs(data.enabled) do
      if type(v) == "boolean" then
        saved[name] = v
      end
    end
  end
end

--- The set of switched-on checks: config defaults overridden by the saved choices.
function M.enabled()
  load_state()
  local set = {}
  for name, v in pairs(config.get().checks.enabled) do
    if v then
      set[name] = true
    end
  end
  for name, v in pairs(saved) do
    set[name] = v or nil
  end
  return set
end

local function save_state()
  local p = M.state_path()
  vim.fn.mkdir(vim.fn.fnamemodify(p, ":h"), "p")
  local tmp = p .. ".tmp"
  local f = assert(io.open(tmp, "wb"))
  f:write(vim.json.encode({ enabled = saved }))
  f:close()
  assert(vim.uv.fs_rename(tmp, p))
end

local function harper_namespaces()
  local ids = {}
  for id, info in pairs(vim.diagnostic.get_namespaces()) do
    if info.name:find("quire_harper", 1, true) then
      ids[#ids + 1] = id
    end
  end
  return ids
end

--- Harper's diagnostics show only while the buffer's checks are on and grammar is enabled.
local function apply_grammar(buf)
  local on = vim.b[buf].quire_checks == true and M.enabled().grammar == true
  for _, id in ipairs(harper_namespaces()) do
    vim.diagnostic.enable(on, { bufnr = buf, ns_id = id })
  end
end
M.apply_grammar = apply_grammar

function M.render(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local cfg = config.get()
  local first, last = view.visible_range(buf, cfg.checks.lookahead)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local a = checks.analyze(lines, first, last, M.enabled())
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, m in ipairs(a.marks) do
    local group = GROUP[m.check]
    if m.check == "rhythm" then
      group = "QuireLen" .. (m.bucket or 3)
    end
    pcall(vim.api.nvim_buf_set_extmark, buf, ns, m.srow - 1, m.scol, {
      end_row = m.erow - 1, end_col = m.ecol, hl_group = group, priority = PRIORITY[m.check] or 95,
    })
  end
  cache[buf] = { marks = a.marks, paragraphs = a.paragraphs }
  if cfg.margins.fallback and not require("quire.zen").has_margins(buf) then
    for _, p in ipairs(a.paragraphs) do
      pcall(vim.api.nvim_buf_set_extmark, buf, ns, p.last - 1, 0, {
        virt_text = { { string.format("%d words", p.words), "QuireMargin" } },
        virt_text_pos = "eol",
      })
    end
  end
  vim.api.nvim_exec_autocmds("User", { pattern = "QuireAnnotated", data = { buf = buf }, modeline = false })
end

local function refresh_all()
  for buf in pairs(attached) do
    if vim.api.nvim_buf_is_valid(buf) then
      M.render(buf)
      apply_grammar(buf)
    end
  end
end

function M.set(name, on)
  load_state()
  saved[name] = on and true or false
  save_state()
  refresh_all()
end

function M.toggle(name)
  M.set(name, not M.enabled()[name])
end

function M.attach(buf)
  attached[buf] = true
  local debounced = view.debounce(150, function()
    if attached[buf] then
      M.render(buf)
    end
  end)
  local group = vim.api.nvim_create_augroup("quire_checks_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, { group = group, buffer = buf, callback = debounced })
  vim.api.nvim_create_autocmd("WinScrolled", { group = group, callback = debounced })
  local echoed = false
  local explain = view.debounce(150, function()
    if not attached[buf] or vim.api.nvim_get_current_buf() ~= buf then
      return
    end
    local s = require("quire.zen").state(buf)
    if s and s.right then
      return
    end
    local cursor = vim.api.nvim_win_get_cursor(0)
    local msgs = M.explanations(buf, cursor[1], cursor[2])
    if #msgs > 0 then
      local msg = table.concat(msgs, "  ·  ")
      local room = math.max(10, vim.v.echospace - 1)
      if vim.fn.strdisplaywidth(msg) > room then
        msg = vim.fn.strcharpart(msg, 0, room - 1) .. "…"
      end
      vim.api.nvim_echo({ { msg, "QuireExplain" } }, false, {})
      echoed = true
    elseif echoed then
      vim.api.nvim_echo({ { "" } }, false, {})
      echoed = false
    end
  end)
  vim.api.nvim_create_autocmd("CursorMoved", { group = group, buffer = buf, callback = explain })
  M.render(buf)
  apply_grammar(buf)
end

function M.detach(buf)
  if not attached[buf] then
    return
  end
  attached[buf] = nil
  cache[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_checks_" .. buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

function M.marks_at(buf, row, col)
  local c = cache[buf]
  return c and checks.at(c.marks, row, col) or {}
end

--- Messages explaining everything marked at (row, col).
function M.explanations(buf, row, col)
  local out = {}
  for _, m in ipairs(M.marks_at(buf, row, col)) do
    out[#out + 1] = m.message
  end
  if vim.b[buf].quire_checks and M.enabled().grammar then
    local ids = {}
    for _, id in ipairs(harper_namespaces()) do
      ids[id] = true
    end
    for _, d in ipairs(vim.diagnostic.get(buf, { lnum = row - 1 })) do
      if ids[d.namespace] and d.col <= col and col < (d.end_col or d.col + 1) then
        out[#out + 1] = "Grammar: " .. d.message
      end
    end
  end
  return out
end

local function harper_count(buf)
  local n = 0
  local ids = {}
  for _, id in ipairs(harper_namespaces()) do
    ids[id] = true
  end
  for _, d in ipairs(vim.diagnostic.get(buf)) do
    if ids[d.namespace] then
      n = n + 1
    end
  end
  return n
end

--- The check list: toggle with <CR>, <Space> or x.
function M.panel()
  local buf = vim.api.nvim_get_current_buf()
  local counts = checks.counts(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
  counts.grammar = harper_count(buf)
  local pbuf = vim.api.nvim_create_buf(false, true)
  vim.bo[pbuf].bufhidden = "wipe"
  local function draw()
    local enabled = M.enabled()
    local out = {}
    for _, c in ipairs(checks.CHECKS) do
      out[#out + 1] = string.format(" [%s] %-11s %-30s %5s", enabled[c.name] and "x" or " ", c.name, c.label, tostring(counts[c.name] or 0))
    end
    out[#out + 1] = ""
    out[#out + 1] = " <CR>/<Space> toggle   q close"
    vim.bo[pbuf].modifiable = true
    vim.api.nvim_buf_set_lines(pbuf, 0, -1, false, out)
    vim.bo[pbuf].modifiable = false
    vim.api.nvim_buf_clear_namespace(pbuf, ns, 0, -1)
    for i, c in ipairs(checks.CHECKS) do
      local group = c.name == "rhythm" and "QuireLen3" or c.group
      vim.api.nvim_buf_set_extmark(pbuf, ns, i - 1, 5, { end_col = 16, hl_group = group })
    end
  end
  draw()
  local width, height = 60, #checks.CHECKS + 2
  local win = vim.api.nvim_open_win(pbuf, true, {
    relative = "editor", width = width, height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2)),
    col = math.max(0, math.floor((vim.o.columns - width) / 2)),
    border = "rounded", title = " Quire checks ", style = "minimal", zindex = 100,
  })
  local function toggle()
    local i = vim.api.nvim_win_get_cursor(win)[1]
    local c = checks.CHECKS[i]
    if c then
      M.toggle(c.name)
      draw()
    end
  end
  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  for _, key in ipairs({ "<CR>", "<Space>", "x" }) do
    vim.keymap.set("n", key, toggle, { buffer = pbuf, nowait = true })
  end
  for _, key in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", key, close, { buffer = pbuf, nowait = true })
  end
  return pbuf, win
end

--- Every issue in the buffer as a location list.
function M.issues(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local a = checks.analyze(lines, 1, #lines, M.enabled())
  local items = {}
  for _, m in ipairs(a.marks) do
    if m.check ~= "rhythm" then
      items[#items + 1] = { bufnr = buf, lnum = m.srow, col = m.scol + 1, text = "[" .. m.check .. "] " .. m.message }
    end
  end
  if #items == 0 then
    vim.notify("Quire: no issues")
    return
  end
  table.sort(items, function(x, y)
    if x.lnum ~= y.lnum then
      return x.lnum < y.lnum
    end
    return x.col < y.col
  end)
  vim.fn.setloclist(0, items)
  vim.fn.setloclist(0, {}, "a", { title = "Quire issues" })
  if not pcall(vim.cmd, "lopen") then
    local shown = {}
    for i = 1, math.min(#items, 30) do
      shown[i] = string.format("%d: %s", items[i].lnum, items[i].text)
    end
    vim.lsp.util.open_floating_preview(shown, "text", { border = "rounded", max_width = 100, focus_id = "quire_issues" })
  end
end

return M
