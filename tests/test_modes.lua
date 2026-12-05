local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")

local T = {}

local LONG = "This sentence keeps going and going because the writer never stops adding more clauses, qualifications, "
  .. "asides, and further observations that nobody asked for, until the reader loses the thread entirely and gives up."

local function setup(name)
  quire.setup({
    harper = { enabled = false },
    goals = { stats_path = H.tmp((name or "modes") .. "-stats.json") },
    snapshots = { dir = H.tmp((name or "modes") .. "-snaps") },
    checks = { state_path = H.tmp((name or "modes") .. "-checks.json") },
  })
  require("quire.annotate")._reset()
end

local function count(buf, ns)
  return #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {})
end

function T.page_lights_the_current_sentence_and_closes()
  setup()
  local buf = H.scratch({ "First paragraph here.", "", "Middle paragraph. Two sentences.", "", "Last one." }, "markdown")
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  local focus = require("quire.focus")
  quire.page(buf, true)
  H.eq(H.floats(), 2, "backdrop and page")
  H.eq(count(buf, focus.ns), 2, "everything but the current sentence is dimmed")
  H.eq(vim.b[buf].quire_page, true)
  quire.page(buf, false)
  H.eq(H.floats(), 0, "page closed")
  H.eq(count(buf, focus.ns), 0, "dimming cleared")
end

function T.checks_draw_marks_and_stop_the_dimming()
  setup()
  local buf = H.scratch({ "Short one.", "", LONG }, "markdown")
  local annotate = require("quire.annotate")
  local focus = require("quire.focus")
  quire.page(buf, true)
  quire.checks(buf, true)
  H.eq(count(buf, focus.ns), 0, "no dimming while revising")
  local lens, words = 0, 0
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, annotate.ns, 0, -1, { details = true })) do
    if m[4].hl_group and m[4].hl_group:match("^QuireLen") then
      lens = lens + 1
    end
    if m[4].virt_text and m[4].virt_text[1][1]:match("^%d+ words$") then
      words = words + 1
    end
  end
  H.eq(lens >= 2, true, "sentence length colours")
  H.eq(words, 2, "paragraph counts at the end of paragraphs when the margins do not fit")
  H.eq(quire.statusline():find("checks", 1, true) ~= nil, true)
  quire.checks(buf, false)
  H.eq(count(buf, annotate.ns), 0, "checks cleared")
  H.eq(count(buf, focus.ns) > 0, true, "dimming back")
  quire.page(buf, false)
end

function T.checks_work_without_the_page()
  setup()
  local buf = H.scratch({ "She quickly ate it." }, "markdown")
  quire.checks(buf, true)
  H.eq(H.floats(), 0)
  H.eq(count(buf, require("quire.annotate").ns) > 0, true)
  quire.checks(buf, false)
end

function T.closing_the_page_window_turns_the_page_off()
  setup()
  vim.o.laststatus = 2
  local buf = H.scratch({ "Some text." }, "markdown")
  quire.page(buf, true)
  H.eq(vim.o.laststatus, 3)
  vim.cmd("quit")
  vim.wait(200, function()
    return vim.b[buf].quire_page == false
  end)
  H.eq(vim.o.laststatus, 2)
  H.eq(H.floats(), 0)
  H.eq(vim.b[buf].quire_page, false)
end

return T
