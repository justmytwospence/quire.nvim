local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")

local T = {}

local LONG = "This sentence keeps going and going because the writer never stops adding more clauses, qualifications, "
  .. "asides, and further observations that nobody asked for, until the reader loses the thread entirely and gives up."

local function setup()
  quire.setup({
    harper = { enabled = false },
    goals = { stats_path = H.tmp("modes-stats.json") },
    snapshots = { dir = H.tmp("modes-snaps") },
  })
end

function T.draft_and_off()
  setup()
  local buf = H.scratch({ "First paragraph here.", "", "Middle paragraph. Two sentences.", "", "Last one." }, "markdown")
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  local focus = require("quire.focus")
  quire.mode(buf, "draft")
  H.eq(H.floats(), 2, "floats in draft")
  H.eq(#vim.api.nvim_buf_get_extmarks(buf, focus.ns, 0, -1, {}), 2, "focus extmarks")
  H.eq(vim.diagnostic.is_enabled({ bufnr = buf }), false, "diagnostics off in draft")
  H.eq(vim.b[buf].quire_mode, "draft")
  quire.mode(buf, "off")
  H.eq(H.floats(), 0, "floats closed")
  H.eq(#vim.api.nvim_buf_get_extmarks(buf, focus.ns, 0, -1, {}), 0, "focus cleared")
  H.eq(vim.diagnostic.is_enabled({ bufnr = buf }), true, "diagnostics back on")
end

function T.edit_draws_checks_and_fallback_counts()
  setup()
  local buf = H.scratch({ "Short one.", "", LONG }, "markdown")
  quire.mode(buf, "edit")
  local annotate = require("quire.annotate")
  local marks = vim.api.nvim_buf_get_extmarks(buf, annotate.ns, 0, -1, { details = true })
  local lens, fallback = 0, 0
  for _, m in ipairs(marks) do
    if m[4].hl_group and m[4].hl_group:match("^QuireLen") then
      lens = lens + 1
    end
    if m[4].virt_text and m[4].virt_text[1][1]:match("%dw · grade") then
      fallback = fallback + 1
    end
  end
  H.eq(lens >= 2, true, "sentence length colours")
  H.eq(fallback, 2, "end-of-line counts without margins")
  quire.mode(buf, "off")
  H.eq(#vim.api.nvim_buf_get_extmarks(buf, annotate.ns, 0, -1, {}), 0, "cleared on off")
end

function T.closing_the_float_restores_laststatus()
  setup()
  vim.o.laststatus = 2
  local buf = H.scratch({ "Some text." }, "markdown")
  quire.mode(buf, "draft")
  H.eq(vim.o.laststatus, 3)
  vim.cmd("quit")
  H.eq(vim.o.laststatus, 2)
  H.eq(H.floats(), 0)
  quire.mode(buf, "off")
end

return T
