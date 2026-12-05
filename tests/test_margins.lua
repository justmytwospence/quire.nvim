local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local zen = require("quire.zen")
local margins = require("quire.margins")

local T = {}

local M = { left = 16, right = 40, min_left = 5, min_right = 20, gap = 2 }

function T.layout_always_centres_like_goyo()
  local a = zen.layout(200, 80, M, "full")
  H.eq({ a.col, a.left.col, a.left.width, a.right.col, a.right.width }, { 60, 42, 16, 142, 40 })
  local b = zen.layout(130, 80, M, "full")
  H.eq({ b.col, b.left.width, b.right.col, b.right.width }, { 25, 16, 107, 23 })
  local c = zen.layout(105, 80, M, "full")
  H.eq({ c.col, c.left.col, c.left.width, c.right }, { 12, 0, 10, nil })
  local d = zen.layout(90, 80, M, "full")
  H.eq({ d.col, d.left, d.right }, { 5, nil, nil })
  local e = zen.layout(77, 80, M, "quiet")
  H.eq({ e.col, e.width, e.left, e.right }, { 2, 73, nil, nil })
  local f = zen.layout(200, 80, M, nil)
  H.eq({ f.col, f.left, f.right }, { 60, nil, nil })
end

function T.vertical_padding()
  H.eq({ zen.vertical(40, 1, 0.85) }, { 3, 32 })
  H.eq({ zen.vertical(40, 1, 1) }, { 0, 38 })
end

function T.wrap()
  H.eq(margins.wrap("aaa bbb ccc", 7), { "aaa bbb", "ccc" })
  H.eq(margins.wrap("abcdefghij", 4), { "abcd", "efgh", "ij" })
end

function T.stack_avoids_overlap_and_drops_overflow()
  local placed = margins.stack({
    { row = 2, lines = { "a", "b", "c" } },
    { row = 3, lines = { "d" } },
    { row = 9, lines = { "e" } },
    { row = 12, lines = { "f" } },
  }, 10)
  H.eq({ placed[1].row, placed[2].row, placed[3].row }, { 2, 5, 9 })
  H.eq(#placed, 3)
end

function T.spark()
  local s, hls = margins.spark({ 3, 12, 40 }, { 4, 9, 17, 25 }, 10)
  H.eq(vim.fn.strchars(s), 3)
  H.eq({ hls[1][3], hls[2][3], hls[3][3] }, { "QuireLen1", "QuireLen3", "QuireLen5" })
  local cut = margins.spark({ 1, 1, 1, 1, 1 }, { 4, 9, 17, 25 }, 3)
  H.eq(vim.fn.strchars(cut), 3)
  H.eq(cut:sub(-3), "…")
end

function T.page_with_checks_shows_counts_and_footnotes_in_the_margins()
  local columns, lines = vim.o.columns, vim.o.lines
  vim.o.columns, vim.o.lines = 200, 40
  quire.setup({
    harper = { enabled = false },
    goals = { stats_path = H.tmp("mg-stats.json") },
    snapshots = { dir = H.tmp("mg-snaps") },
    checks = { state_path = H.tmp("mg-checks.json") },
  })
  local buf = H.scratch({ "First sentence here.[^1] Second sentence follows.", "", "[^1]: A footnote about it." }, "markdown")
  quire.page(buf, true)
  quire.checks(buf, true)
  vim.cmd("redraw")
  H.eq(H.floats(), 4)
  margins.render(buf)
  local s = zen.state(buf)
  local left = vim.api.nvim_buf_get_lines(s.left.buf, 0, 1, false)[1]
  local right = vim.api.nvim_buf_get_lines(s.right.buf, 0, 1, false)[1]
  H.eq(left:match("6 words$") ~= nil, true, "left margin ends with the word count: " .. left)
  H.eq(right:sub(1, 2), "1 ", "right margin starts with the footnote label")
  quire.checks(buf, false)
  quire.page(buf, false)
  H.eq(H.floats(), 0)
  vim.o.columns, vim.o.lines = columns, lines
end

return T
