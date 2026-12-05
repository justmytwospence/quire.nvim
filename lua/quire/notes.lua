local config = require("quire.config")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_notes")
M.ns = ns

vim.diagnostic.config({
  virtual_text = false,
  virtual_lines = { current_line = true },
  underline = true,
  signs = true,
  severity_sort = true,
}, ns)

local SYSTEM = [[You are a careful line and developmental editor. Give margin notes on the text; never rewrite it and never return replacement text. Preserve the author's voice. At most %d notes, most important first. Each quote must be an exact, contiguous substring of the text, 3 to 80 characters. Reply with JSON only: {"notes":[{"quote":"...","kind":"clarity|concision|tone|structure|logic|word-choice|grammar","note":"one sentence"}]}]]

function M.system_prompt()
  local cfg = config.get().notes
  local prompt = string.format(SYSTEM, cfg.max_notes)
  local f = io.open(cfg.style_file or "", "rb")
  if f then
    local style = f:read("*a")
    f:close()
    if style and style:match("%S") then
      prompt = prompt .. "\n\nHouse style:\n" .. style
    end
  end
  return prompt
end

--- Notes from a reply: { {quote, note, kind} } or nil, error.
function M.parse(s)
  local a = s:find("{", 1, true)
  local b = s:match(".*()}")
  if not a or not b or b < a then
    return nil, "no JSON object in the reply"
  end
  local ok, data = pcall(vim.json.decode, s:sub(a, b))
  if not ok or type(data) ~= "table" or type(data.notes) ~= "table" then
    return nil, "the reply is not valid notes JSON"
  end
  local out = {}
  for _, n in ipairs(data.notes) do
    if type(n) == "table" and type(n.quote) == "string" and type(n.note) == "string" then
      out[#out + 1] = { quote = n.quote, note = n.note, kind = type(n.kind) == "string" and n.kind or "note" }
    end
  end
  return out
end

-- Collapses whitespace and curly quotes; maps each output byte back to the original.
local function normalize(s)
  local out, map, emap = {}, {}, {}
  local i, n = 1, #s
  local prev_space = false
  while i <= n do
    local c = s:sub(i, i)
    local three = s:sub(i, i + 2)
    local len, rep = 1, c
    if three == "\226\128\152" or three == "\226\128\153" then
      len, rep = 3, "'"
    elseif three == "\226\128\156" or three == "\226\128\157" then
      len, rep = 3, '"'
    elseif c:match("%s") then
      rep = " "
    end
    if rep == " " then
      if prev_space then
        emap[#out] = i + len - 1
      else
        out[#out + 1] = " "
        map[#out], emap[#out] = i, i + len - 1
      end
      prev_space = true
    else
      out[#out + 1] = rep
      map[#out], emap[#out] = i, i + len - 1
      prev_space = false
    end
    i = i + len
  end
  return table.concat(out), map, emap
end

--- Diagnostics for notes on lines (the text of rows l1..), anchored on their quotes.
function M.place(lines, l1, notes)
  local joined = table.concat(lines, "\n")
  local starts, off = {}, 0
  for i, line in ipairs(lines) do
    starts[i] = off
    off = off + #line + 1
  end
  local function pos(o)
    for i = #starts, 1, -1 do
      if starts[i] <= o then
        return l1 - 1 + i - 1, o - starts[i]
      end
    end
    return l1 - 1, 0
  end
  local nh, nmap, nemap
  local out = {}
  for _, n in ipairs(notes) do
    local a, b = joined:find(n.quote, 1, true)
    if not a then
      if not nh then
        nh, nmap, nemap = normalize(joined)
      end
      local nq = normalize(n.quote)
      local na, nb = nh:find(nq, 1, true)
      if na then
        a, b = nmap[na], nemap[nb]
      end
    end
    local d = { severity = vim.diagnostic.severity.INFO, source = "quire" }
    if a then
      d.lnum, d.col = pos(a - 1)
      d.end_lnum, d.end_col = pos(b)
      d.message = "[" .. n.kind .. "] " .. n.note
    else
      d.lnum, d.col = l1 - 1, 0
      d.end_lnum, d.end_col = l1 - 1, #(lines[1] or "")
      d.message = '"' .. n.quote .. '" [' .. n.kind .. "] " .. n.note
    end
    out[#out + 1] = d
  end
  return out
end

--- Ask the configured editor for notes on rows l1..l2 and show them as diagnostics.
function M.request(buf, l1, l2, label)
  local cfg = config.get().notes
  local lines = vim.api.nvim_buf_get_lines(buf, l1 - 1, l2, false)
  local body = table.concat(lines, "\n")
  local system = M.system_prompt()
  local argv
  if cfg.build_cmd then
    argv = cfg.build_cmd(system, body)
  else
    argv = vim.deepcopy(cfg.command)
    vim.list_extend(argv, { "--system-prompt", system, "Text to review:\n\n" .. body })
  end
  vim.notify("Quire: asking for notes on " .. (label or "the text") .. "…")
  vim.system(argv, { text = true, timeout = cfg.timeout }, function(res)
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(buf) then
        return
      end
      if res.code ~= 0 then
        local first = (res.stderr or ""):match("[^\n]+") or ("exit " .. res.code)
        vim.notify("Quire: notes failed: " .. first, vim.log.levels.ERROR)
        return
      end
      local notes, err = M.parse(res.stdout or "")
      if not notes then
        vim.notify("Quire: notes failed: " .. err, vim.log.levels.ERROR)
        return
      end
      local merged = {}
      for _, d in ipairs(vim.diagnostic.get(buf, { namespace = ns })) do
        if d.lnum < l1 - 1 or d.lnum > l2 - 1 then
          merged[#merged + 1] = d
        end
      end
      vim.list_extend(merged, M.place(lines, l1, notes))
      vim.diagnostic.set(ns, buf, merged)
      vim.notify("Quire: " .. #notes .. " notes")
    end)
  end)
end

local hidden = 0

--- Hide (on = false) or show (on = true) the notes' inline virtual lines; calls nest.
function M.set_inline(on)
  if on then
    hidden = math.max(0, hidden - 1)
  else
    hidden = hidden + 1
  end
  vim.diagnostic.config({ virtual_lines = (hidden == 0) and { current_line = true } or false }, ns)
end

function M.clear(buf)
  vim.diagnostic.reset(ns, buf)
end

--- Remove the notes under the cursor.
function M.dismiss(buf)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row, col = cursor[1] - 1, cursor[2]
  local keep, removed = {}, 0
  for _, d in ipairs(vim.diagnostic.get(buf, { namespace = ns })) do
    local after_start = row > d.lnum or (row == d.lnum and col >= d.col)
    local before_end = row < d.end_lnum or (row == d.end_lnum and col < d.end_col)
    if after_start and before_end then
      removed = removed + 1
    else
      keep[#keep + 1] = d
    end
  end
  vim.diagnostic.set(ns, buf, keep)
  if removed == 0 then
    vim.notify("Quire: no note here")
  end
end

function M.jump(count)
  vim.diagnostic.jump({ count = count, namespace = ns, float = false })
end

return M
