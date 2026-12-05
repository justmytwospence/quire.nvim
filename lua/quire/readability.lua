local config = require("quire.config")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_readability")
M.ns = ns

local function set(str)
  local t = {}
  for w in str:gmatch("%S+") do
    t[w] = true
  end
  return t
end

local ADVERB_EXCEPTIONS = set([[only family reply early likely apply supply belly holy ugly july italy fly rely ally
  bully daily weekly monthly yearly friendly lovely lonely lively costly silly jelly hourly elderly]])
local BE = set("am is are was were be been being")
local IRREGULAR = set([[born bought brought built caught chosen done drawn driven eaten fallen felt forgotten found
  given gone held hidden known laid led left lost made meant met paid put read run said seen sent set shown shut sold
  spent spoken stolen taken taught thought told understood won worn written]])
local NOT_PARTICIPLES = set("need speed seed weed indeed hundred bleed breed feed greed proceed succeed exceed")
local QUALIFIERS = set([[very really just quite rather somewhat actually basically simply literally perhaps maybe fairly
  pretty]])
local PHRASES = { { "sort", "of" }, { "kind", "of" }, { "a", "bit" }, { "a", "little" } }

local function is_adverb(lw)
  return #lw >= 5 and lw:match("^%a+ly$") ~= nil and not ADVERB_EXCEPTIONS[lw]
end

local function is_participle(lw)
  return #lw >= 4 and not NOT_PARTICIPLES[lw] and (lw:match("ed$") ~= nil or IRREGULAR[lw] == true)
end

-- Maps a 0-based offset in a sentence's text to (row, col).
local function locator(lines, s, kind)
  local starts = { { 0, s.srow, s.scol } }
  for nl in s.text:gmatch("()\n") do
    local row = s.srow + #starts
    starts[#starts + 1] = { nl, row, text.prefix_len(lines[row] or "", kind, false) }
  end
  return function(off)
    local seg = starts[1]
    for _, x in ipairs(starts) do
      if x[1] <= off then
        seg = x
      else
        break
      end
    end
    return seg[2], seg[3] + (off - seg[1])
  end
end

--- Analyse the prose blocks that intersect rows first..last (pure).
function M.analyze(lines, first, last)
  local cfg = config.get().readability
  local out = { sentences = {}, marks = {}, paragraphs = {} }
  for _, b in ipairs(text.blocks(lines)) do
    if b.kind ~= "heading" and b.last >= first and b.first <= last then
      local total_w, total_s, total_syl = 0, 0, 0
      for _, s in ipairs(text.sentences(lines, b.first, b.last, b.kind)) do
        local words = text.words(s.text)
        local syl = 0
        for _, w in ipairs(words) do
          syl = syl + text.syllables(w.word)
        end
        local n = #words
        local grade = text.grade(n, 1, syl)
        local level
        if n >= cfg.very_long or (n >= cfg.min_words and grade >= cfg.very_hard) then
          level = "very_hard"
        elseif n >= cfg.long or (n >= cfg.min_words and grade >= cfg.hard) then
          level = "hard"
        end
        out.sentences[#out.sentences + 1] = {
          srow = s.srow, scol = s.scol, erow = s.erow, ecol = s.ecol, words = n, grade = grade, level = level,
        }
        total_w, total_s, total_syl = total_w + n, total_s + 1, total_syl + syl

        local locate = locator(lines, s, b.kind)
        local function mark(w, kind)
          local row, col = locate(w.s)
          out.marks[#out.marks + 1] = { row = row, scol = col, ecol = col + (w.e - w.s), kind = kind }
        end
        local lower = {}
        for i, w in ipairs(words) do
          lower[i] = w.word:lower()
        end
        for i, w in ipairs(words) do
          local lw = lower[i]
          if is_adverb(lw) then
            mark(w, "adverb")
          end
          if BE[lw] then
            local j = i + 1
            if lower[j] and lower[j]:match("ly$") then
              j = j + 1
            end
            if lower[j] and is_participle(lower[j]) then
              mark(w, "passive")
              mark(words[j], "passive")
            end
          end
          if QUALIFIERS[lw] then
            mark(w, "qualifier")
          else
            for _, phrase in ipairs(PHRASES) do
              if lw == phrase[1] and lower[i + 1] == phrase[2] then
                mark(w, "qualifier")
                mark(words[i + 1], "qualifier")
              end
            end
          end
        end
      end
      if b.kind == "paragraph" and total_s > 0 then
        out.paragraphs[#out.paragraphs + 1] = { last_row = b.last, grade = text.grade(total_w, total_s, total_syl) }
      end
    end
  end
  return out
end

--- Totals for the whole document, as display lines.
function M.summary(lines)
  local a = M.analyze(lines, 1, #lines)
  local words, syl_total, hard, very = 0, 0, 0, 0
  local kinds = { adverb = 0, passive = 0, qualifier = 0 }
  for _, s in ipairs(a.sentences) do
    words = words + s.words
    if s.level == "hard" then
      hard = hard + 1
    elseif s.level == "very_hard" then
      very = very + 1
    end
  end
  for _, m in ipairs(a.marks) do
    if m.kind == "passive" then
      kinds.passive = kinds.passive + 0.5
    else
      kinds[m.kind] = kinds[m.kind] + 1
    end
  end
  for _, b in ipairs(text.blocks(lines)) do
    if b.kind ~= "heading" then
      for _, s in ipairs(text.sentences(lines, b.first, b.last, b.kind)) do
        for _, w in ipairs(text.words(s.text)) do
          syl_total = syl_total + text.syllables(w.word)
        end
      end
    end
  end
  return {
    string.format("Words %d, sentences %d, about %d min to read", words, #a.sentences, math.ceil(words / 238)),
    string.format("Grade level %.1f", text.grade(words, #a.sentences, syl_total)),
    string.format("Hard sentences %d, very hard %d", hard, very),
    string.format("Adverbs %d, passive %d, qualifiers %d", kinds.adverb, kinds.passive, kinds.qualifier),
  }
end

local MARK_GROUP = { adverb = "QuireAdverb", passive = "QuirePassive", qualifier = "QuireQualifier" }
local LEVEL_GROUP = { hard = "QuireHard", very_hard = "QuireVeryHard" }

function M.render(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local cfg = config.get().readability
  local first, last = view.visible_range(buf, cfg.margin)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local a = M.analyze(lines, first, last)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, s in ipairs(a.sentences) do
    if s.level then
      vim.api.nvim_buf_set_extmark(buf, ns, s.srow - 1, s.scol, {
        end_row = s.erow - 1, end_col = s.ecol, hl_group = LEVEL_GROUP[s.level], priority = 90,
      })
    end
  end
  for _, m in ipairs(a.marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, m.row - 1, m.scol, {
      end_col = m.ecol, hl_group = MARK_GROUP[m.kind], priority = 95,
    })
  end
  if cfg.paragraph_grade then
    for _, p in ipairs(a.paragraphs) do
      vim.api.nvim_buf_set_extmark(buf, ns, p.last_row - 1, 0, {
        virt_text = { { "grade " .. math.floor(p.grade + 0.5), "QuireGrade" } }, virt_text_pos = "eol",
      })
    end
  end
end

local enabled = {}

function M.is_enabled(buf)
  return enabled[buf] == true
end

function M.enable(buf)
  if enabled[buf] then
    return
  end
  enabled[buf] = true
  local debounced = view.debounce(150, function()
    if enabled[buf] then
      M.render(buf)
    end
  end)
  local group = vim.api.nvim_create_augroup("quire_readability_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, { group = group, buffer = buf, callback = debounced })
  vim.api.nvim_create_autocmd("WinScrolled", { group = group, callback = debounced })
  M.render(buf)
end

function M.disable(buf)
  enabled[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_readability_" .. buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

function M.toggle(buf)
  if enabled[buf] then
    M.disable(buf)
  else
    M.enable(buf)
  end
end

return M
