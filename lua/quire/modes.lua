-- Two switches per buffer: the writing page, and the prose checks.
--   page on,  checks off: centred page, current sentence lit, quiet margins (writing)
--   page on,  checks on:  centred page, checks and full margins (revising)
--   page off, checks on:  checks in the normal window
local config = require("quire.config")

local M = {}

local hinted = false

local function set_spell(buf, value)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_set_option_value("spell", value, { scope = "local", win = win })
  end
end

function M.page_on(buf)
  return vim.b[buf].quire_page == true
end

function M.checks_on(buf)
  return vim.b[buf].quire_checks == true
end

--- Bring the buffer's windows, checks and highlights in line with its two switches.
function M.apply(buf)
  local zen = require("quire.zen")
  local focus = require("quire.focus")
  local annotate = require("quire.annotate")
  local page, checks = M.page_on(buf), M.checks_on(buf)
  local margins = checks and "full" or "quiet"

  if page then
    if zen.is_open(buf) then
      zen.set_margins(buf, margins)
    else
      zen.open(buf, { margins = margins })
    end
  else
    zen.close(buf)
  end

  if page and not checks then
    focus.enable(buf)
    focus.typewriter(buf, config.get().zen.typewriter)
  else
    focus.disable(buf)
    focus.typewriter(buf, false)
  end

  if checks then
    annotate.attach(buf)
  else
    annotate.detach(buf)
  end
  annotate.apply_grammar(buf)
  set_spell(buf, checks and not require("quire.harper").available)
  vim.cmd("redrawstatus")

  if page and not hinted then
    hinted = true
    local keys = require("quire.keys")
    local hint = string.format("Quire · %s checks · :Quire for everything else", keys.display("checks"))
    local room = math.max(10, vim.v.echospace - 1)
    if vim.fn.strdisplaywidth(hint) > room then
      hint = vim.fn.strcharpart(hint, 0, room)
    end
    vim.api.nvim_echo({ { hint, "QuireMargin" } }, false, {})
  end
end

function M.set_page(buf, on)
  vim.b[buf].quire_page = on and true or false
  M.apply(buf)
end

function M.set_checks(buf, on)
  vim.b[buf].quire_checks = on and true or false
  M.apply(buf)
end

function M.toggle_page(buf)
  M.set_page(buf, not M.page_on(buf))
end

function M.toggle_checks(buf)
  M.set_checks(buf, not M.checks_on(buf))
end

--- The page was closed from outside (:q in its window).
function M.page_closed(buf)
  if vim.api.nvim_buf_is_valid(buf) and M.page_on(buf) then
    vim.b[buf].quire_page = false
    M.apply(buf)
  end
end

return M
