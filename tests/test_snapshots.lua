local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local snapshots = require("quire.snapshots")

local T = {}

local function setup(name, keep)
  local dir = H.tmp(name)
  quire.setup({
    harper = { enabled = false },
    goals = { stats_path = H.tmp(name .. "-stats.json") },
    snapshots = { dir = dir, auto_keep = keep or 48 },
  })
  local buf = H.scratch({ "the quick brown fox" }, "markdown")
  vim.api.nvim_buf_set_name(buf, H.tmp(name .. "-doc.md"))
  return buf, dir
end

function T.take_writes_index_and_content_and_skips_unchanged()
  local buf, dir = setup("snap1")
  local e = snapshots.take(buf, "First draft", "named")
  H.eq(e.name, "First draft")
  H.eq(#snapshots.list(buf), 1)
  H.eq(vim.fn.glob(dir .. "/*/index.json") ~= "", true)
  H.eq(vim.fn.glob(dir .. "/*/*first-draft.md") ~= "", true)
  H.eq(snapshots.take(buf, "Same again", "named"), nil)
  H.eq(#snapshots.list(buf), 1)
end

function T.auto_snapshots_are_pruned_but_named_kept()
  local buf = setup("snap2", 2)
  snapshots.take(buf, "milestone", "named")
  for i = 1, 3 do
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "version " .. i })
    snapshots.take(buf, "auto " .. i, "auto")
  end
  local list = snapshots.list(buf)
  local autos, named = 0, 0
  for _, e in ipairs(list) do
    if e.kind == "auto" then
      autos = autos + 1
    else
      named = named + 1
    end
  end
  H.eq({ autos, named }, { 2, 1 })
  H.eq(list[1].name, "auto 3")
end

function T.word_diff_marks_added_and_shows_deleted()
  local buf = setup("snap3")
  local entry = snapshots.take(buf, "old", "named")
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "the quick red fox" })
  snapshots.diff(buf, entry)
  local marks = vim.api.nvim_buf_get_extmarks(buf, snapshots.ns, 0, -1, { details = true })
  local added, deleted = {}, {}
  for _, m in ipairs(marks) do
    if m[4].hl_group == "QuireDiffAdd" then
      added[#added + 1] = vim.api.nvim_buf_get_lines(buf, 0, -1, false)[1]:sub(m[3] + 1, m[4].end_col)
    elseif m[4].virt_text then
      deleted[#deleted + 1] = m[4].virt_text[1][1]
    end
  end
  H.eq(added, { "red" })
  H.eq(#deleted, 1)
  H.eq(deleted[1]:find("brown", 1, true) ~= nil, true)
  snapshots.diff_off(buf)
  H.eq(#vim.api.nvim_buf_get_extmarks(buf, snapshots.ns, 0, -1, {}), 0)
end

return T
