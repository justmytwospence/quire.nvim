-- The prose checks: one pure analyzer for every mark the editor can draw.
-- Rows are 1-based, columns are 0-based bytes, ends are exclusive.
local config = require("quire.config")
local lexicon = require("quire.lexicon")
local stopwords = require("quire.stopwords")
local text = require("quire.text")

local M = {}

M.CHECKS = {
  { name = "rhythm", group = "QuireLen3", label = "Sentence length colours" },
  { name = "difficulty", group = "QuireHard", label = "Hard and very hard sentences" },
  { name = "grammar", group = "DiagnosticUnderlineInfo", label = "Harper grammar and spelling" },
  { name = "adverb", group = "QuireAdverb", label = "Adverbs" },
  { name = "passive", group = "QuirePassive", label = "Passive voice" },
  { name = "hedge", group = "QuireHedge", label = "Hedges and qualifiers" },
  { name = "filler", group = "QuireFiller", label = "Filler and intensifiers" },
  { name = "complex", group = "QuireComplex", label = "Complex words" },
  { name = "wordy", group = "QuireWordy", label = "Wordy phrases" },
  { name = "cliche", group = "QuireCliche", label = "Clichés" },
  { name = "redundant", group = "QuireRedundant", label = "Redundancies" },
  { name = "expletive", group = "QuireExpletive", label = '"There are" openings' },
  { name = "opener", group = "QuireOpener", label = "Repeated sentence openers" },
  { name = "overused", group = "QuireRepeat", label = "Overused words" },
  { name = "sticky", group = "QuireSticky", label = "Sticky sentences" },
  { name = "monotony", group = "QuireMonotone", label = "Monotonous rhythm" },
  { name = "typography", group = "QuireTypo", label = "Typography" },
  { name = "filter", group = "QuireFilter", label = "Filter words (fiction)" },
}

local phrase_cache
local function phrases()
  if phrase_cache then
    return phrase_cache
  end
  local t = {}
  for p, alt in pairs(lexicon.wordy) do
    t[#t + 1] = { p, "wordy", alt }
  end
  for p, alt in pairs(lexicon.redundant) do
    t[#t + 1] = { p, "redundant", alt }
  end
  for _, p in ipairs(lexicon.hedge_phrases) do
    t[#t + 1] = { p, "hedge" }
  end
  for _, p in ipairs(lexicon.filler_phrases) do
    t[#t + 1] = { p, "filler" }
  end
  for _, p in ipairs(lexicon.cliche_phrases) do
    t[#t + 1] = { p, "cliche" }
  end
  table.sort(t, function(a, b)
    if #a[1] ~= #b[1] then
      return #a[1] > #b[1]
    end
    return a[1] < b[1]
  end)
  phrase_cache = t
  return t
end

local function word_byte(c)
  return c ~= "" and c:match("[%w\128-\255]") ~= nil
end

local function is_adverb(lw)
  return #lw >= 5
    and lw:match("^%a+ly$") ~= nil
    and not lexicon.adverb_exceptions[lw]
    and not lexicon.filler_words[lw]
    and not lexicon.hedge_words[lw]
end

local function is_participle(lw)
  return #lw >= 4 and not lexicon.not_participles[lw] and (lw:match("ed$") ~= nil or lexicon.irregular[lw] == true)
end

local function typography(out, line, row, start)
  local spans = {}
  for a, b in line:gmatch("()`[^`]*`()") do
    spans[#spans + 1] = { a, b }
  end
  local function in_code(pos)
    for _, sp in ipairs(spans) do
      if pos >= sp[1] and pos < sp[2] then
        return true
      end
    end
    return false
  end
  local function add(a, b, msg)
    out.marks[#out.marks + 1] = { srow = row, scol = a, erow = row, ecol = b, check = "typography", message = msg }
  end

  local init = start
  while true do
    local _, _, p1, p2 = line:find("%S()  +()%S", init)
    if not p1 then
      break
    end
    if p1 - 1 >= start and not in_code(p1) then
      add(p1 - 1, p2 - 1, "Typography: double space.")
    end
    init = p2
  end
  init = start
  while true do
    local _, _, p1, p2 = line:find("%S() +()[,.;:!?]", init)
    if not p1 then
      break
    end
    if p1 - 1 >= start and not in_code(p1) then
      add(p1 - 1, p2 - 1, "Typography: space before punctuation.")
    end
    init = p2
  end
  init = start
  while true do
    local a = line:find("--", init, true)
    if not a then
      break
    end
    local prev, nxt = line:sub(a - 1, a - 1), line:sub(a + 2, a + 2)
    local ok = a - 1 >= start + 1
      and prev ~= "-"
      and nxt ~= "-"
      and nxt ~= ""
      and (prev == " " or word_byte(prev))
      and (nxt == " " or word_byte(nxt))
      and not in_code(a)
    if ok then
      add(a - 1, a + 1, "Typography: use an em dash (—).")
    end
    init = a + 2
  end
  init = start
  while true do
    local a, e = line:find("[!?][!?]+", init)
    if not a then
      break
    end
    if a - 1 >= start and not in_code(a) then
      add(a - 1, e, "Typography: repeated punctuation.")
    end
    init = e + 1
  end
end

--- Analyse the prose blocks intersecting rows first..last (pure).
--- enabled: a set of check names, or nil for all.
function M.analyze(lines, first, last, enabled)
  local cfg = config.get()
  local ck, rd = cfg.checks, cfg.readability
  local function on(name)
    return enabled == nil or enabled[name] == true
  end
  local out = { sentences = {}, marks = {}, paragraphs = {} }

  for _, b in ipairs(text.blocks(lines)) do
    if b.kind ~= "heading" and b.kind ~= "footnote" and b.last >= first and b.first <= last then
      local total_w, total_syl = 0, 0
      local lengths, buckets, lows, firstwords, locates = {}, {}, {}, {}, {}
      local counts, found = {}, {}
      local sents = text.sentences(lines, b.first, b.last, b.kind)

      for si, s in ipairs(sents) do
        local words = text.words(s.text)
        local n = #words
        local locate = text.locator(lines, s, b.kind)
        local lower, syl = {}, 0
        for i, w in ipairs(words) do
          lower[i] = w.word:lower()
          syl = syl + text.syllables(w.word)
        end
        local grade = text.grade(n, 1, syl)
        local level
        if n >= rd.very_long or (n >= rd.min_words and grade >= rd.very_hard) then
          level = "very_hard"
        elseif n >= rd.long or (n >= rd.min_words and grade >= rd.hard) then
          level = "hard"
        end
        local bucket = text.bucket(n, ck.rhythm)
        out.sentences[#out.sentences + 1] = {
          srow = s.srow, scol = s.scol, erow = s.erow, ecol = s.ecol,
          words = n, grade = grade, level = level, bucket = bucket, syllables = syl,
        }
        total_w, total_syl = total_w + n, total_syl + syl
        lengths[si], buckets[si], lows[si], firstwords[si], locates[si] = n, bucket, lower[1], words[1], locate

        local function mark(a, e, check, message)
          if not on(check) then
            return
          end
          local srow, scol = locate(a)
          local erow, ecol = locate(e - 1)
          out.marks[#out.marks + 1] = {
            srow = srow, scol = scol, erow = erow, ecol = ecol + 1, check = check, message = message,
          }
        end
        local function span(check, message)
          if on(check) then
            out.marks[#out.marks + 1] = {
              srow = s.srow, scol = s.scol, erow = s.erow, ecol = s.ecol, check = check, message = message,
            }
          end
        end

        if n > 0 then
          span("rhythm", string.format("Sentence length: %d words.", n))
          if on("rhythm") then
            out.marks[#out.marks].bucket = bucket
          end
          if level then
            span(
              "difficulty",
              string.format("%s to read: grade %d, %d words.", level == "very_hard" and "Very hard" or "Hard", math.floor(grade + 0.5), n)
            )
            if on("difficulty") then
              out.marks[#out.marks].level = level
            end
          end
        end

        for i, w in ipairs(words) do
          local lw = lower[i]
          if is_adverb(lw) then
            mark(w.s, w.e, "adverb", "Adverb: a stronger verb usually does this word's job.")
          end
          if lexicon.be[lw] then
            local j = i + 1
            if lower[j] and lower[j]:match("ly$") then
              j = j + 1
            end
            if lower[j] and is_participle(lower[j]) then
              mark(w.s, words[j].e, "passive", "Passive voice: say who acts.")
            end
          end
          if lexicon.hedge_words[lw] then
            mark(w.s, w.e, "hedge", "Hedge: commit to the claim or cut it.")
          end
          if lexicon.filler_words[lw] then
            mark(w.s, w.e, "filler", string.format("Filler: '%s' rarely adds meaning.", lw))
          end
          if lexicon.complex[lw] then
            mark(w.s, w.e, "complex", string.format("Complex word: try '%s'.", lexicon.complex[lw]))
          end
          if lexicon.filter[lw] then
            mark(w.s, w.e, "filter", "Filter word: show the thing itself, not the act of perceiving it.")
          end
          if lexicon.cliche_words[lw] then
            mark(w.s, w.e, "cliche", "Cliché: say it plainly.")
          end
          if on("overused") and #lw >= ck.overused.min_length and not stopwords[lw] then
            counts[lw] = (counts[lw] or 0) + 1
            found[#found + 1] = { locate = locate, w = w, lw = lw }
          end
        end

        -- multi-word phrases, matched on a lowercase copy with line breaks as spaces
        local lt = (s.text:lower():gsub("\n", " "))
        for _, ph in ipairs(phrases()) do
          local check = ph[2]
          if on(check) then
            local init = 1
            while true do
              local a, e = lt:find(ph[1], init, true)
              if not a then
                break
              end
              if not word_byte(a > 1 and lt:sub(a - 1, a - 1) or "") and not word_byte(lt:sub(e + 1, e + 1)) then
                local msg
                if check == "wordy" then
                  msg = ph[3] == "" and "Wordy: cut it." or string.format("Wordy: try '%s'.", ph[3])
                elseif check == "redundant" then
                  msg = string.format("Redundant: '%s' says the same.", ph[3])
                elseif check == "hedge" then
                  msg = "Hedge: commit to the claim or cut it."
                elseif check == "filler" then
                  msg = string.format("Filler: '%s' rarely adds meaning.", ph[1])
                else
                  msg = "Cliché: say it plainly."
                end
                mark(a - 1, e, check, msg)
              end
              init = e + 1
            end
          end
        end

        -- expletive openings
        if on("expletive") and n >= 2 then
          local w1, w2, w4 = lower[1], lower[2], lower[4]
          local aux = { is = true, are = true, was = true, were = true, will = true, has = true, have = true }
          if w1 == "there" and aux[w2] then
            mark(words[1].s, words[2].e, "expletive", "Expletive opening: start with the real subject.")
          elseif w1 == "there's" or w1 == "there’s" then
            mark(words[1].s, words[1].e, "expletive", "Expletive opening: start with the real subject.")
          elseif w1 == "it" and (w2 == "is" or w2 == "was") and (w4 == "that" or w4 == "to") then
            mark(words[1].s, words[2].e, "expletive", "Expletive opening: start with the real subject.")
          end
        end

        -- sticky sentences
        if on("sticky") and n >= ck.sticky.min_words then
          local glue = 0
          for i = 1, n do
            if lexicon.glue[lower[i]] then
              glue = glue + 1
            end
          end
          if glue / n >= ck.sticky.ratio then
            span("sticky", string.format("Sticky sentence: %d%% glue words.", math.floor(glue / n * 100 + 0.5)))
          end
        end
      end

      -- repeated openers
      if on("opener") then
        local run = 1
        for si = 2, #sents do
          if lows[si] and lows[si] == lows[si - 1] then
            run = run + 1
            local w = firstwords[si]
            local srow, scol = locates[si](w.s)
            local erow, ecol = locates[si](w.e - 1)
            out.marks[#out.marks + 1] = {
              srow = srow, scol = scol, erow = erow, ecol = ecol + 1, check = "opener",
              message = string.format("Repeated opener: %d sentences in a row start with '%s'.", run, lows[si]),
            }
          else
            run = 1
          end
        end
      end

      -- monotonous rhythm
      if on("monotony") then
        local si = 1
        while si <= #sents do
          local sj = si
          while sj + 1 <= #sents and buckets[sj + 1] == buckets[si] and lengths[sj + 1] > 0 do
            sj = sj + 1
          end
          if lengths[si] > 0 and sj - si + 1 >= 3 then
            for k = si + 2, sj do
              local w = firstwords[k]
              local srow, scol = locates[k](w.s)
              local erow, ecol = locates[k](w.e - 1)
              out.marks[#out.marks + 1] = {
                srow = srow, scol = scol, erow = erow, ecol = ecol + 1, check = "monotony",
                message = string.format(
                  "Monotonous rhythm: %d sentences in a row of %s words.", k - si + 1, text.BUCKET_LABELS[buckets[si]]
                ),
              }
            end
          end
          si = sj + 1
        end
      end

      -- overused words
      for _, f in ipairs(found) do
        if counts[f.lw] >= ck.overused.min_count then
          local srow, scol = f.locate(f.w.s)
          local erow, ecol = f.locate(f.w.e - 1)
          out.marks[#out.marks + 1] = {
            srow = srow, scol = scol, erow = erow, ecol = ecol + 1, check = "overused",
            message = string.format("Overused: '%s' appears %d times in this paragraph.", f.lw, counts[f.lw]),
          }
        end
      end

      -- typography
      if on("typography") then
        for row = b.first, b.last do
          local start = text.prefix_len(lines[row], b.kind, row == b.first)
          typography(out, lines[row], row, start)
        end
      end

      if (b.kind == "paragraph" or b.kind == "quote") and #sents > 0 then
        out.paragraphs[#out.paragraphs + 1] = {
          first = b.first, last = b.last, kind = b.kind, words = total_w,
          grade = text.grade(total_w, #sents, total_syl), lengths = lengths,
        }
      end
    end
  end
  return out
end

--- Number of marks per check over the whole document, with every check on.
function M.counts(lines)
  local a = M.analyze(lines, 1, #lines, nil)
  local counts = {}
  for _, m in ipairs(a.marks) do
    counts[m.check] = (counts[m.check] or 0) + 1
  end
  return counts
end

--- Totals for the whole document, as display lines.
function M.summary(lines)
  local a = M.analyze(lines, 1, #lines, nil)
  local words, syl, hard, very = 0, 0, 0, 0
  for _, s in ipairs(a.sentences) do
    words, syl = words + s.words, syl + s.syllables
    if s.level == "hard" then
      hard = hard + 1
    elseif s.level == "very_hard" then
      very = very + 1
    end
  end
  local counts = {}
  for _, m in ipairs(a.marks) do
    counts[m.check] = (counts[m.check] or 0) + 1
  end
  local out = {
    string.format("Words %d, sentences %d, about %d min to read", words, #a.sentences, math.ceil(words / 238)),
    string.format("Grade level %.1f", text.grade(words, #a.sentences, syl)),
    string.format("Hard sentences %d, very hard %d", hard, very),
  }
  for _, c in ipairs(M.CHECKS) do
    if c.name ~= "rhythm" and c.name ~= "grammar" and (counts[c.name] or 0) > 0 then
      out[#out + 1] = string.format("%-26s %d", c.label, counts[c.name])
    end
  end
  return out
end

--- Marks containing (row, col), excluding sentence-length colours.
function M.at(marks, row, col)
  local k = row * 1000000 + col
  local out = {}
  for _, m in ipairs(marks) do
    if m.check ~= "rhythm" and m.srow * 1000000 + m.scol <= k and k < m.erow * 1000000 + m.ecol then
      out[#out + 1] = m
    end
  end
  return out
end

return M
