local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local notes = require("quire.notes")

local T = {}

function T.parse_tolerates_fences_and_rejects_garbage()
  local raw = 'Here you go:\n```json\n{"notes":[{"quote":"a b","kind":"clarity","note":"x"},{"bad":1}]}\n```\nbye'
  local list = notes.parse(raw)
  H.eq(#list, 1)
  H.eq(list[1].quote, "a b")
  H.eq((notes.parse("no json here")), nil)
  H.eq((notes.parse('{"notes": 5}')), nil)
end

function T.place_exact_normalized_and_fallback()
  local lines = { "The meeting was “very”  important.", "Second line here." }
  local ds = notes.place(lines, 10, {
    { quote = "Second line", note = "n1", kind = "tone" },
    { quote = '"very" important', note = "n2", kind = "word-choice" },
    { quote = "nonexistent words", note = "n3", kind = "logic" },
  })
  H.eq({ ds[1].lnum, ds[1].col, ds[1].end_lnum, ds[1].end_col }, { 10, 0, 10, 11 })
  H.eq(ds[1].message, "[tone] n1")
  local l = lines[1]
  H.eq(l:sub(ds[2].col + 1, ds[2].end_col), "“very”  important")
  H.eq(ds[2].lnum, 9)
  H.eq({ ds[3].lnum, ds[3].col }, { 9, 0 })
  H.eq(ds[3].message, '"nonexistent words" [logic] n3')
end

function T.request_sets_diagnostics_and_keeps_others()
  quire.setup({ harper = { enabled = false }, goals = { stats_path = H.tmp("notes-stats.json") }, snapshots = { dir = H.tmp("notes-snaps") } })
  local fixture = vim.fn.getcwd() .. "/tests/fixtures/notes.json"
  require("quire.config").get().notes.build_cmd = function()
    return { "cat", fixture }
  end
  local buf = H.scratch({
    "The meeting was very important.", "", "We decided to go forward with the plan.",
    "", "", "", "", "", "", "Elsewhere in the text.",
  }, "markdown")
  vim.diagnostic.set(notes.ns, buf, {
    { lnum = 9, col = 0, end_lnum = 9, end_col = 5, message = "old", severity = vim.diagnostic.severity.INFO },
  })
  notes.request(buf, 1, 3, "the paragraph")
  vim.wait(5000, function()
    return #vim.diagnostic.get(buf, { namespace = notes.ns }) == 3
  end)
  local ds = vim.diagnostic.get(buf, { namespace = notes.ns })
  H.eq(#ds, 3)
  local messages = vim.tbl_map(function(d)
    return d.message
  end, ds)
  table.sort(messages)
  H.eq(messages[1], "[concision] Say what the plan is.")
  H.eq(messages[2], "[word-choice] Pick a stronger word than very.")
  H.eq(messages[3], "old")
end

return T
