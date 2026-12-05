-- The page margins: paragraph counts on the left, footnotes and notes on the right.
local config = require("quire.config")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_margins")
M.ns = ns

local SPARK = { "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" }

--- Greedy word wrap by display width.
function M.wrap(str, width)
  local lines, cur = {}, ""
  width = math.max(1, width)
  for word in str:gmatch("%S+") do
    while vim.fn.strdisplaywidth(word) > width do
      if cur ~= "" then
        lines[#lines + 1] = cur
        cur = ""
      end
      lines[#lines + 1] = vim.fn.strcharpart(word, 0, width)
      word = vim.fn.strcharpart(word, width)
    end
    if word ~= "" then
      if cur == "" then
        cur = word
      elseif vim.fn.strdisplaywidth(cur) + 1 + vim.fn.strdisplaywidth(word) <= width then
        cur = cur .. " " .. word
      else
        lines[#lines + 1] = cur
        cur = word
      end
    end
  end
  if cur ~= "" then
    lines[#lines + 1] = cur
  end
  return lines
end

--- Place items ({row, lines, hl}) top to bottom without overlap; drop what falls off the page.
function M.stack(items, height)
  local indexed = {}
  for i, it in ipairs(items) do
    indexed[i] = { i = i, it = it }
  end
  table.sort(indexed, function(a, b)
    if a.it.row ~= b.it.row then
      return a.it.row < b.it.row
    end
    return a.i < b.i
  end)
  local out, free = {}, 0
  for _, x in ipairs(indexed) do
    local it = x.it
    local row = math.max(it.row, free)
    if row < height then
      local n = math.min(#it.lines, height - row)
      local hl = {}
      for _, h in ipairs(it.hl or {}) do
        if h[1] <= n then
          hl[#hl + 1] = h
        end
      end
      out[#out + 1] = { row = row, lines = vim.list_slice(it.lines, 1, n), hl = hl }
      free = row + n
    end
  end
  return out
end

--- One bar per sentence, coloured by length bucket. Returns text and { {col_start, col_end, group} }.
function M.spark(lengths, bounds, max)
  if max < 1 then
    return "", {}
  end
  local out, hls = "", {}
  local keep = #lengths
  local cut = #lengths > max
  if cut then
    keep = max - 1
  end
  for i = 1, keep do
    local n = lengths[i]
    local ch = SPARK[math.min(8, math.max(1, math.ceil(n / 5)))]
    hls[#hls + 1] = { #out, #out + #ch, "QuireLen" .. text.bucket(n, bounds) }
    out = out .. ch
  end
  if cut then
    hls[#hls + 1] = { #out, #out + 3, "QuireMargin" }
    out = out .. "…"
  end
  return out, hls
end

local function thousands(n)
  local s = tostring(n)
  while true do
    local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    s = r
    if k == 0 then
      break
    end
  end
  return s
end

local section_cache = {}

local function section_words(buf, lines, row)
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local c = section_cache[buf]
  if not c or c.tick ~= tick then
    c = { tick = tick, rows = {} }
    section_cache[buf] = c
  end
  if not c.rows[row] then
    local a, b = text.section(lines, row)
    c.rows[row] = text.count_words(vim.list_slice(lines, a, b))
  end
  return c.rows[row]
end

local function pad_left(str, hls, width)
  local pad = math.max(0, width - vim.fn.strdisplaywidth(str))
  local shifted = {}
  for i, h in ipairs(hls) do
    shifted[i] = { h[1] + pad, h[2] + pad, h[3] }
  end
  return string.rep(" ", pad) .. str, shifted
end

local function write(margin, rows, extmarks, height)
  if not margin or not vim.api.nvim_win_is_valid(margin.win) or not vim.api.nvim_buf_is_valid(margin.buf) then
    return
  end
  local out = {}
  for i = 1, height do
    out[i] = rows[i] or ""
  end
  vim.api.nvim_buf_set_lines(margin.buf, 0, -1, false, out)
  vim.api.nvim_buf_clear_namespace(margin.buf, ns, 0, -1)
  for _, e in ipairs(extmarks) do
    pcall(vim.api.nvim_buf_set_extmark, margin.buf, ns, e[1], e[2], { end_col = e[3], hl_group = e[4] })
  end
end

function M.render(buf)
  local zen = require("quire.zen")
  if not zen.has_margins(buf) then
    return
  end
  local s = zen.state(buf)
  if not vim.api.nvim_win_is_valid(s.win) or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local cfg = config.get()
  local full = s.margins == "full"
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local height = vim.api.nvim_win_get_height(s.win)
  local w0, wend = vim.fn.line("w0", s.win), vim.fn.line("w$", s.win)
  local top = vim.fn.win_screenpos(s.win)[1]
  local cursor = vim.api.nvim_win_get_cursor(s.win)

  local function rowof(lnum, col)
    local p = vim.fn.screenpos(s.win, lnum, col + 1)
    if p.row == 0 then
      return nil
    end
    return p.row - top
  end

  -- inline notes give way to the right margin while it exists
  local want_hidden = full and s.right ~= nil
  if want_hidden ~= (s.hidden == true) then
    require("quire.notes").set_inline(not want_hidden)
    s.hidden = want_hidden
  end

  if s.left then
    local width = s.left.width
    local rows, marks = {}, {}
    local paragraphs = require("quire.checks").analyze(lines, w0, wend, {}).paragraphs
    local anchors = {}
    for _, p in ipairs(paragraphs) do
      local anchor = rowof(p.first, 0)
      if not anchor and p.first < w0 and p.last >= w0 then
        anchor = 0
      end
      if anchor and anchor < height and not rows[anchor + 1] then
        local count = tostring(p.words)
        local group
        if cursor[1] >= p.first and cursor[1] <= p.last then
          group = "QuireCountCurrent"
        elseif not full then
          group = "QuireDim"
        elseif p.words >= cfg.paragraphs.very_long then
          group = "QuireCountVeryLong"
        elseif p.words >= cfg.paragraphs.long then
          group = "QuireCountLong"
        else
          group = "QuireCount"
        end
        -- "56 words" when it fits, else the bare number
        if #count + 6 <= width then
          count = count .. " words"
        end
        local str, hls = count, { { 0, #count, group } }
        if full then
          local sp, sph = M.spark(p.lengths, cfg.checks.rhythm, width - #count - 1)
          if sp ~= "" then
            str = sp .. " " .. count
            hls = vim.list_extend(sph, { { #sp + 1, #sp + 1 + #count, group } })
          end
        end
        if vim.fn.strdisplaywidth(str) > width then
          goto continue
        end
        local line, shifted = pad_left(str, hls, width)
        rows[anchor + 1] = line
        for _, h in ipairs(shifted) do
          marks[#marks + 1] = { anchor, h[1], h[2], h[3] }
        end
        anchors[#anchors + 1] = { anchor = anchor, p = p }
      end
      ::continue::
    end
    if full then
      for _, a in ipairs(anchors) do
        local p = a.p
        local last_row = rowof(p.last, #lines[p.last])
        local g = math.floor(p.grade + 0.5)
        local str = "grade " .. g
        if #str <= width and not rows[a.anchor + 2] and a.anchor + 1 < height
          and ((last_row and last_row > a.anchor) or p.last > wend) then
          local group = p.grade >= cfg.readability.very_hard and "QuireGradeVeryHard"
            or p.grade >= cfg.readability.hard and "QuireGradeHard"
            or "QuireGrade"
          local line, shifted = pad_left(str, { { 0, #str, group } }, width)
          rows[a.anchor + 2] = line
          marks[#marks + 1] = { a.anchor + 1, shifted[1][1], shifted[1][2], group }
        end
      end
      for _, b in ipairs(text.blocks(lines)) do
        if b.kind == "heading" and b.first >= w0 and b.first <= wend then
          local r = rowof(b.first, 0)
          local str = thousands(section_words(buf, lines, b.first)) .. " words"
          if r and r < height and not rows[r + 1] and #str <= width then
            local line, shifted = pad_left(str, { { 0, #str, "QuireSection" } }, width)
            rows[r + 1] = line
            marks[#marks + 1] = { r, shifted[1][1], shifted[1][2], "QuireSection" }
          end
        end
      end
    end
    write(s.left, rows, marks, height)
  end

  if s.right then
    local width = s.right.width
    local items = {}
    if full then
      local annotate = require("quire.annotate")
      local r = rowof(cursor[1], cursor[2]) or 0
      for _, msg in ipairs(annotate.explanations(buf, cursor[1], cursor[2])) do
        local wrapped = M.wrap("› " .. msg, width)
        items[#items + 1] = {
          row = r, lines = wrapped,
          hl = { { 1, 0, 3, "QuireExplainLabel" }, { 1, 3, #wrapped[1], "QuireExplain" } },
        }
      end
    end
    local notes_ns = require("quire.notes").ns
    local parsed = require("quire.footnotes").parse(lines)
    for _, ref in ipairs(parsed.refs) do
      if ref.row >= w0 and ref.row <= wend then
        local r = rowof(ref.row, ref.col)
        if r then
          local def = parsed.defs[ref.id]
          local indent = #ref.label + 1
          local out, hl = {}, {}
          if def then
            local wrapped = M.wrap(def, width - indent)
            for i, l in ipairs(wrapped) do
              out[i] = (i == 1 and (ref.label .. " ") or string.rep(" ", indent)) .. l
              if i == 1 then
                hl[#hl + 1] = { 1, 0, #ref.label, "QuireFootnoteLabel" }
                hl[#hl + 1] = { 1, indent, #out[1], "QuireFootnote" }
              else
                hl[#hl + 1] = { i, indent, #out[i], "QuireFootnote" }
              end
            end
          else
            out = { ref.label .. " (missing definition)" }
            hl = { { 1, 0, #out[1], "QuireCountVeryLong" } }
          end
          items[#items + 1] = { row = r, lines = out, hl = hl }
        end
      end
    end
    if full then
      for _, d in ipairs(vim.diagnostic.get(buf, { namespace = notes_ns })) do
        if d.lnum + 1 >= w0 and d.lnum + 1 <= wend then
          local r = rowof(d.lnum + 1, d.col)
          if r then
            local wrapped = M.wrap(d.message, width)
            local label = d.message:match("^(%b[])") or ""
            local hl = {}
            if label ~= "" and #label <= #wrapped[1] then
              hl[#hl + 1] = { 1, 0, #label, "QuireNoteKind" }
              hl[#hl + 1] = { 1, #label, #wrapped[1], "QuireNote" }
            else
              hl[#hl + 1] = { 1, 0, #wrapped[1], "QuireNote" }
            end
            for i = 2, #wrapped do
              hl[#hl + 1] = { i, 0, #wrapped[i], "QuireNote" }
            end
            items[#items + 1] = { row = r, lines = wrapped, hl = hl }
          end
        end
      end
    end
    local rows, marks = {}, {}
    for _, placed in ipairs(M.stack(items, height)) do
      for i, l in ipairs(placed.lines) do
        rows[placed.row + i] = l
      end
      for _, h in ipairs(placed.hl) do
        marks[#marks + 1] = { placed.row + h[1] - 1, h[2], h[3], h[4] }
      end
    end
    write(s.right, rows, marks, height)
  end
end

function M.attach(buf)
  local zen = require("quire.zen")
  local s = zen.state(buf)
  if not s then
    return
  end
  local group = vim.api.nvim_create_augroup("quire_margins_" .. buf, { clear = true })
  local slow = view.debounce(120, function()
    M.render(buf)
  end)
  local fast = view.debounce(30, function()
    M.render(buf)
  end)
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, { group = group, buffer = buf, callback = slow })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, { group = group, buffer = buf, callback = fast })
  vim.api.nvim_create_autocmd("DiagnosticChanged", { group = group, buffer = buf, callback = slow })
  vim.api.nvim_create_autocmd("WinScrolled", { group = group, pattern = tostring(s.win), callback = fast })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "QuireAnnotated",
    callback = function(ev)
      if ev.data and ev.data.buf == buf then
        fast()
      end
    end,
  })
end

--- Stop rendering; s is the zen state being torn down.
function M.detach(buf, s)
  pcall(vim.api.nvim_del_augroup_by_name, "quire_margins_" .. buf)
  section_cache[buf] = nil
  if s and s.hidden then
    s.hidden = false
    require("quire.notes").set_inline(true)
  end
end

return M
