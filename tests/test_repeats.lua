local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local repeats = require("quire.repeats")

local T = {}

function T.three_in_a_paragraph_are_marked()
  local m = repeats.analyze({ "Growth matters. Growth compounds. Growth wins." }, 1, 1)
  H.eq(#m, 3)
  H.eq(m[1].word, "growth")
end

function T.split_across_paragraphs_is_not()
  local m = repeats.analyze({ "Growth matters. Growth compounds.", "", "Growth wins." }, 1, 3)
  H.eq(#m, 0)
end

function T.function_words_are_ignored()
  H.eq(#repeats.analyze({ "This that this that this that." }, 1, 1), 0)
end

return T
