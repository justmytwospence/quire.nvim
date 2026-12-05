-- Pure text functions: no buffer access. Rows are 1-based, columns are 0-based bytes.
local M = {}

local ELLIPSIS = "\226\128\166" -- …
local RSQUO = "\226\128\153" -- ’
local RDQUO = "\226\128\157" -- ”

local ABBREVIATIONS = {}
for w in
  ([[mr mrs ms dr prof sr jr st vs etc e.g i.e cf al fig no vol inc ltd co jan feb mar apr jun jul aug sep sept oct nov dec]]):gmatch(
    "%S+"
  )
do
  ABBREVIATIONS[w] = true
end

--- Replace typographic dashes and quotes with spaces of the same byte length.
function M.normalize(s)
  for _, ch in ipairs({ "\226\128\148", "\226\128\147", "\226\128\156", RDQUO, "\226\128\152", ELLIPSIS }) do
    s = s:gsub(ch, string.rep(" ", #ch))
  end
  return s
end

--- Kind of block a line would start.
function M.kind_of(line)
  if line:match("^%s*#+%s") then
    return "heading"
  elseif line:match("^%s*[-*+]%s") or line:match("^%s*%d+[.)]%s") then
    return "list"
  elseif line:match("^%s*>") then
    return "quote"
  end
  return "paragraph"
end

--- Byte length of the markers and indentation that precede the prose on a line.
function M.prefix_len(line, kind, first)
  if kind == "heading" then
    return #(line:match("^%s*#+%s*") or "")
  elseif kind == "quote" then
    return #(line:match("^%s*>[%s>]*") or "")
  elseif kind == "list" and first ~= false then
    local m = line:match("^%s*[-*+]%s+") or line:match("^%s*%d+[.)]%s+") or line:match("^%s*")
    return #m
  end
  return #(line:match("^%s*") or "")
end

--- Blocks of prose: { {kind, first, last} }, 1-based inclusive.
function M.blocks(lines)
  local out = {}
  local cur
  local function close()
    if cur then
      out[#out + 1] = cur
      cur = nil
    end
  end
  local i = 1
  if lines[1] and lines[1]:match("^%-%-%-%s*$") then
    for j = 2, #lines do
      if lines[j]:match("^%-%-%-%s*$") or lines[j]:match("^%.%.%.%s*$") then
        i = j + 1
        break
      end
    end
  end
  local fence = false
  for n = i, #lines do
    local line = lines[n]
    if line:match("^%s*```") or line:match("^%s*~~~") then
      close()
      fence = not fence
    elseif fence then
      -- inside fenced code
    elseif line:match("^%s*$") then
      close()
    elseif line:match("^%s*#+%s") then
      close()
      out[#out + 1] = { kind = "heading", first = n, last = n }
    elseif line:match("^%s*|") or line:match("^%s*<!%-%-") then
      close()
    elseif line:match("^%s*[-*+]%s") or line:match("^%s*%d+[.)]%s") then
      close()
      cur = { kind = "list", first = n, last = n }
    elseif line:match("^%s*>") then
      if cur and cur.kind == "quote" then
        cur.last = n
      else
        close()
        cur = { kind = "quote", first = n, last = n }
      end
    else
      if cur and (cur.kind == "paragraph" or cur.kind == "list") then
        cur.last = n
      else
        close()
        cur = { kind = "paragraph", first = n, last = n }
      end
    end
  end
  close()
  return out
end

--- The block containing a row, or nil.
function M.block_at(blocks, row)
  for _, b in ipairs(blocks) do
    if row >= b.first and row <= b.last then
      return b
    end
  end
end

--- Rows of the section holding row: from its heading to just before the next heading of the same or higher level.
function M.section(lines, row)
  local heads = {}
  for _, b in ipairs(M.blocks(lines)) do
    if b.kind == "heading" then
      heads[#heads + 1] = { row = b.first, level = #lines[b.first]:match("^%s*(#+)") }
    end
  end
  local start, level = 1, 0
  for _, h in ipairs(heads) do
    if h.row <= row then
      start, level = h.row, h.level
    end
  end
  local stop = #lines
  for _, h in ipairs(heads) do
    if h.row > start and h.row > row and (level == 0 or h.level <= level) then
      stop = h.row - 1
      break
    end
  end
  return start, stop
end

local function is_space(c)
  return c == " " or c == "\t" or c == "\n" or c == "\r"
end

--- Sentences of a block: { {srow, scol, erow, ecol, text} } (end exclusive).
function M.sentences(lines, first, last, kind)
  kind = kind or M.kind_of(lines[first] or "")
  local parts, segs = {}, {}
  local pos = 1
  for row = first, last do
    local line = lines[row]
    local p = M.prefix_len(line, kind, row == first)
    local piece = line:sub(p + 1)
    segs[#segs + 1] = { start = pos, row = row, col = p }
    parts[#parts + 1] = piece
    pos = pos + #piece + 1
  end
  local t = table.concat(parts, "\n")

  local function locate(p)
    local seg = segs[1]
    for _, s in ipairs(segs) do
      if s.start <= p then
        seg = s
      else
        break
      end
    end
    return seg.row, seg.col + (p - seg.start)
  end

  local out = {}
  local function emit(s0, e)
    local srow, scol = locate(s0)
    local erow, ecol = locate(e)
    out[#out + 1] = { srow = srow, scol = scol, erow = erow, ecol = ecol + 1, text = t:sub(s0, e) }
  end

  local len = #t
  local start = 1
  while start <= len and is_space(t:sub(start, start)) do
    start = start + 1
  end
  local i = start
  while i <= len do
    local c = t:sub(i, i)
    local term_len
    if c == "." or c == "!" or c == "?" then
      term_len = 1
    elseif t:sub(i, i + 2) == ELLIPSIS then
      term_len = 3
    end
    if term_len then
      -- consume a run of terminators
      local j = i + term_len
      while j <= len do
        local cj = t:sub(j, j)
        if cj == "." or cj == "!" or cj == "?" then
          j = j + 1
        elseif t:sub(j, j + 2) == ELLIPSIS then
          j = j + 3
        else
          break
        end
      end
      local run = t:sub(i, j - 1)
      local abbreviation = false
      if run == "." then
        local token = t:sub(1, i - 1):match("([%w%.]+)$")
        if token then
          if ABBREVIATIONS[token:lower()] or token:match("^%u$") then
            abbreviation = true
          end
        end
      end
      -- closers
      local k = j
      while k <= len do
        local ck = t:sub(k, k)
        if ck == '"' or ck == "'" or ck == ")" or ck == "]" or ck == "*" or ck == "_" then
          k = k + 1
        elseif t:sub(k, k + 2) == RDQUO or t:sub(k, k + 2) == RSQUO then
          k = k + 3
        else
          break
        end
      end
      local nxt = t:sub(k, k)
      if not abbreviation and (k > len or is_space(nxt)) then
        emit(start, k - 1)
        i = k
        while i <= len and is_space(t:sub(i, i)) do
          i = i + 1
        end
        start = i
      else
        i = k
      end
    else
      i = i + 1
    end
  end
  if start <= len then
    local e = len
    while e >= start and is_space(t:sub(e, e)) do
      e = e - 1
    end
    if e >= start then
      emit(start, e)
    end
  end
  return out
end

--- Words of a string: { {word, s, e} } with 0-based byte offsets, e exclusive.
function M.words(str)
  local n = M.normalize(str)
  local out = {}
  for s, w in n:gmatch("()([%w\128-\255][%w\128-\255'%-]*)") do
    local prev
    repeat
      prev = w
      w = w:gsub("['%-]+$", ""):gsub(RSQUO .. "$", "")
    until w == prev
    if w ~= "" and not (not w:find("%w") and w:byte(1) == 226) then
      out[#out + 1] = { word = w, s = s - 1, e = s - 1 + #w }
    end
  end
  return out
end

--- Number of words in the prose blocks of a list of lines.
function M.count_words(lines)
  local total = 0
  for _, b in ipairs(M.blocks(lines)) do
    for row = b.first, b.last do
      local p = M.prefix_len(lines[row], b.kind, row == b.first)
      total = total + #M.words(lines[row]:sub(p + 1))
    end
  end
  return total
end

--- Estimated syllables in an English word.
function M.syllables(word)
  local w = word:lower():gsub("[^%a]", "")
  if w == "" then
    return 1
  end
  local n = 0
  for _ in w:gmatch("[aeiouy]+") do
    n = n + 1
  end
  if w:sub(-1) == "e" then
    if not w:match("[^aeiouy]le$") then
      n = n - 1
    end
  elseif #w > 4 then
    if w:sub(-2) == "ed" and not w:sub(-3, -3):match("[td]") then
      n = n - 1
    elseif w:sub(-2) == "es" and not w:sub(-3, -3):match("[sxzcg]") then
      n = n - 1
    end
  end
  return math.max(n, 1)
end

--- Flesch-Kincaid grade level.
function M.grade(words, sentences, syllables)
  if words == 0 or sentences == 0 then
    return 0
  end
  return 0.39 * words / sentences + 11.8 * syllables / words - 15.59
end

return M
