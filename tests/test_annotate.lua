local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local annotate = require("quire.annotate")

local T = {}

local function setup(name)
  quire.setup({
    harper = { enabled = false },
    goals = { stats_path = H.tmp(name .. "-stats.json") },
    snapshots = { dir = H.tmp(name .. "-snaps") },
    checks = { state_path = H.tmp(name .. "-checks.json") },
  })
  annotate._reset()
end

local function hl_count(buf, group)
  local n = 0
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, annotate.ns, 0, -1, { details = true })) do
    if m[4].hl_group == group then
      n = n + 1
    end
  end
  return n
end

function T.toggles_persist()
  setup("ann1")
  H.eq(annotate.enabled().adverb, true)
  annotate.set("adverb", false)
  annotate._reset()
  H.eq(annotate.enabled().adverb, nil)
  H.eq(annotate.enabled().passive, true)
  annotate.set("difficulty", true)
  annotate._reset()
  H.eq(annotate.enabled().difficulty, true)
end

function T.render_follows_the_toggles()
  setup("ann2")
  local buf = H.scratch({ "She quickly ate the cake." }, "markdown")
  annotate.attach(buf)
  H.eq(hl_count(buf, "QuireAdverb"), 1)
  annotate.set("adverb", false)
  H.eq(hl_count(buf, "QuireAdverb"), 0)
  annotate.detach(buf)
end

function T.panel_lists_and_toggles_checks()
  setup("ann3")
  local buf = H.scratch({ "The cake was eaten." }, "markdown")
  local pbuf = annotate.panel()
  local lines = vim.api.nvim_buf_get_lines(pbuf, 0, -1, false)
  local row
  for i, l in ipairs(lines) do
    if l:find("[x] passive", 1, true) then
      row = i
    end
  end
  H.eq(row ~= nil, true, "passive is on")
  vim.api.nvim_win_set_cursor(0, { row, 0 })
  vim.api.nvim_feedkeys(vim.keycode("<CR>"), "x", false)
  H.eq(vim.api.nvim_buf_get_lines(pbuf, 0, -1, false)[row]:find("[ ] passive", 1, true) ~= nil, true)
  H.eq(annotate.enabled().passive, nil)
  vim.api.nvim_feedkeys("q", "x", false)
  H.eq(buf ~= nil, true)
end

function T.issues_fill_the_location_list()
  setup("ann4")
  local buf = H.scratch({ "The cake was eaten." }, "markdown")
  annotate.issues(buf)
  local items = vim.fn.getloclist(0)
  H.eq(#items >= 1, true)
  local text = {}
  for _, it in ipairs(items) do
    text[#text + 1] = it.text
  end
  H.eq(table.concat(text, "|"):find("[passive]", 1, true) ~= nil, true)
  vim.cmd("lclose")
end

function T.explanations_at_a_mark()
  setup("ann5")
  local buf = H.scratch({ "The cake was eaten." }, "markdown")
  annotate.attach(buf)
  H.eq(annotate.explanations(buf, 1, 9), { "Passive voice: say who acts." })
  annotate.detach(buf)
end

return T
