local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local checks = require("quire.checks")

local T = {}

-- Marks of one check as "text" strings (single-row marks) over the given lines.
local function found(lines, check, enabled)
  local a = checks.analyze(lines, 1, #lines, enabled)
  local out = {}
  for _, m in ipairs(a.marks) do
    if m.check == check then
      if m.srow == m.erow then
        out[#out + 1] = lines[m.srow]:sub(m.scol + 1, m.ecol)
      else
        out[#out + 1] = "multi:" .. m.srow .. "-" .. m.erow
      end
    end
  end
  return out, a
end

local function message(lines, check)
  local a = checks.analyze(lines, 1, #lines, nil)
  for _, m in ipairs(a.marks) do
    if m.check == check then
      return m.message
    end
  end
end

function T.rhythm_buckets()
  local a = checks.analyze({ "One two three." }, 1, 1, nil)
  H.eq(a.sentences[1].bucket, 1)
  local thirty = string.rep("word ", 29) .. "word."
  H.eq(checks.analyze({ thirty }, 1, 1, nil).sentences[1].bucket, 5)
  H.eq(#found({ thirty }, "rhythm"), 1)
end

function T.difficulty_levels()
  H.eq(checks.analyze({ "The cat sat." }, 1, 1, nil).sentences[1].level, nil)
  local forty = string.rep("word ", 39) .. "word."
  H.eq(checks.analyze({ forty }, 1, 1, nil).sentences[1].level, "very_hard")
  local dense = string.rep("impossible ", 11) .. "impossible."
  H.eq(checks.analyze({ dense }, 1, 1, nil).sentences[1].level, "very_hard")
  H.eq(#found({ forty }, "difficulty"), 1)
end

function T.adverbs_and_passive()
  H.eq((found({ "She quickly ate the family dinner." }, "adverb")), { "quickly" })
  H.eq((found({ "The cake was eaten and the plans were decided." }, "passive")), { "was eaten", "were decided" })
  H.eq((found({ "The cake was happy." }, "passive")), {})
end

function T.hedges_and_fillers()
  H.eq((found({ "It seems the idea is sort of odd." }, "hedge")), { "seems", "sort of" })
  H.eq((found({ "It was very good, of course." }, "filler")), { "very", "of course" })
end

function T.complex_wordy_redundant()
  H.eq((found({ "We utilize tools." }, "complex")), { "utilize" })
  H.eq(message({ "We utilize tools." }, "complex"), "Complex word: try 'use'.")
  H.eq(message({ "We did it in order to win." }, "wordy"), "Wordy: try 'to'.")
  H.eq(message({ "She made a decision quickly." }, "wordy"), "Wordy: try 'decide'.")
  H.eq(message({ "It is important to note that we won." }, "wordy"), "Wordy: cut it.")
  H.eq((found({ "The end result was fine." }, "redundant")), { "end result" })
  H.eq(message({ "The end result was fine." }, "redundant"), "Redundant: 'result' says the same.")
end

function T.cliche_across_a_line_break()
  local lines = { "We will win at the end", "of the day, surely." }
  local got = found(lines, "cliche")
  H.eq(got, { "multi:1-2" })
  local a = checks.analyze(lines, 1, 2, nil)
  for _, m in ipairs(a.marks) do
    if m.check == "cliche" then
      H.eq({ m.srow, m.scol, m.erow, m.ecol }, { 1, 12, 2, 10 })
    end
  end
end

function T.expletive_openings()
  H.eq((found({ "There are many reasons." }, "expletive")), { "There are" })
  H.eq((found({ "It is important to rest." }, "expletive")), { "It is" })
  H.eq((found({ "It is raining." }, "expletive")), {})
end

function T.repeated_openers_and_monotony()
  H.eq((found({ "The cat ran. The dog sat." }, "opener")), { "The" })
  local lines = { "One two three four five six. Seven eight nine ten eleven twelve. Alpha beta gamma delta epsilon zeta. Kappa lambda mu nu xi omicron." }
  local got = found(lines, "monotony")
  H.eq(#got, 2)
end

function T.overused_words()
  H.eq(#found({ "Growth matters. Growth compounds. Growth wins." }, "overused"), 3)
  H.eq(#found({ "Growth matters. Growth compounds.", "", "Growth wins." }, "overused"), 0)
end

function T.sticky_sentences()
  H.eq(#found({ "It is in the way that it was to the end of the day for us." }, "sticky"), 1)
  H.eq(#found({ "Sparrows migrate across continents every autumn, guided by starlight." }, "sticky"), 0)
end

function T.typography()
  H.eq((found({ "Two  spaces here." }, "typography")), { "  " })
  H.eq((found({ "Odd spacing , here." }, "typography")), { " " })
  H.eq((found({ "A--b dash." }, "typography")), { "--" })
  H.eq((found({ "Really?! Yes." }, "typography")), { "?!" })
  H.eq((found({ "Code `a--b` and `x  y` fine." }, "typography")), {})
end

function T.filter_words_only_when_enabled()
  H.eq((found({ "She noticed the door." }, "filter", {})), {})
  H.eq((found({ "She noticed the door." }, "filter", { filter = true })), { "noticed" })
end

function T.footnote_blocks_are_skipped_and_lengths_recorded()
  local lines = { "One two. Three four five.", "", "[^1]: This is very really important." }
  local a = checks.analyze(lines, 1, 3, nil)
  H.eq(#a.paragraphs, 1)
  H.eq(a.paragraphs[1].lengths, { 2, 3 })
  for _, m in ipairs(a.marks) do
    H.eq(m.srow < 3, true, "no marks in the footnote")
  end
end

function T.disabled_checks_produce_no_marks()
  local a = checks.analyze({ "She quickly ate it very fast." }, 1, 1, {})
  H.eq(#a.marks, 0)
  H.eq(#a.sentences, 1)
end

function T.at_and_counts()
  local lines = { "She quickly ate it." }
  local a = checks.analyze(lines, 1, 1, nil)
  local at = checks.at(a.marks, 1, 6)
  H.eq(#at, 1)
  H.eq(at[1].check, "adverb")
  H.eq(checks.counts(lines).adverb, 1)
  H.eq(checks.summary(lines)[1]:find("Words 4", 1, true) ~= nil, true)
end

return T
