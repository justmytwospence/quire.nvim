local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local footnotes = require("quire.footnotes")

local T = {}

function T.refs_and_multiline_definitions()
  local lines = {
    "Intro line.",
    "A claim.[^a] More text.",
    "",
    "Other.",
    "",
    "[^a]: First line",
    "    more text.",
  }
  local p = footnotes.parse(lines)
  H.eq(p.defs.a, "First line more text.")
  H.eq(#p.refs, 1)
  H.eq({ p.refs[1].row, p.refs[1].col, p.refs[1].id, p.refs[1].label }, { 2, 8, "a", "a" })
end

function T.inline_notes_are_numbered()
  local p = footnotes.parse({ "One^[Aside.] and two^[Another *one*.]." })
  H.eq(#p.refs, 2)
  H.eq(p.refs[1].label, "1")
  H.eq(p.refs[2].label, "2")
  H.eq(p.defs[p.refs[1].id], "Aside.")
  H.eq(p.defs[p.refs[2].id], "Another one.")
end

function T.a_definition_is_not_a_reference_and_code_is_ignored()
  local p = footnotes.parse({ "Text.", "", "[^1]: Note.", "", "```", "x[^2]", "```" })
  H.eq(#p.refs, 0)
  H.eq(p.defs["1"], "Note.")
end

return T
