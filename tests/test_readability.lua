local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local readability = require("quire.readability")

local T = {}

local function marks(line)
  local a = readability.analyze({ line }, 1, 1)
  local out = {}
  for _, m in ipairs(a.marks) do
    out[#out + 1] = m.kind .. ":" .. line:sub(m.scol + 1, m.ecol)
  end
  return out
end

function T.short_sentence_has_no_level()
  local a = readability.analyze({ "The cat sat." }, 1, 1)
  H.eq(#a.sentences, 1)
  H.eq(a.sentences[1].level, nil)
end

function T.long_sentences_are_very_hard()
  local forty = string.rep("word ", 39) .. "word."
  H.eq(readability.analyze({ forty }, 1, 1).sentences[1].level, "very_hard")
  local dense = string.rep("impossible ", 11) .. "impossible."
  H.eq(readability.analyze({ dense }, 1, 1).sentences[1].level, "very_hard")
end

function T.adverbs()
  H.eq(marks("She quickly ate the family dinner."), { "adverb:quickly" })
end

function T.passive_voice()
  H.eq(marks("The cake was eaten and the plans were decided."), {
    "passive:was", "passive:eaten", "passive:were", "passive:decided",
  })
  H.eq(marks("The cake was happy."), {})
end

function T.qualifiers()
  H.eq(marks("It was very good and kind of odd."), { "qualifier:very", "qualifier:kind", "qualifier:of" })
end

function T.paragraph_grade_marks_last_row()
  local a = readability.analyze({ "One short line.", "Another short line." }, 1, 2)
  H.eq(#a.paragraphs, 1)
  H.eq(a.paragraphs[1].last_row, 2)
end

return T
