local config = require("quire.config")

local M = {}

local hinted = {}

local function set_spell(buf, value)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.wo[win].spell = value
  end
end

function M.current(buf)
  return vim.b[buf].quire_mode or "off"
end

function M.set(buf, name)
  local zen = require("quire.zen")
  local focus = require("quire.focus")
  local annotate = require("quire.annotate")
  local harper = require("quire.harper")
  zen.close(buf)
  focus.disable(buf)
  focus.typewriter(buf, false)
  annotate.detach(buf)

  if name == "draft" then
    zen.open(buf, { margins = "quiet" })
    focus.enable(buf)
    if config.get().zen.typewriter then
      focus.typewriter(buf, true)
    end
    vim.diagnostic.enable(false, { bufnr = buf })
    set_spell(buf, false)
  elseif name == "edit" then
    vim.diagnostic.enable(true, { bufnr = buf })
    zen.open(buf, { margins = "full" })
    annotate.attach(buf)
    set_spell(buf, not harper.available)
  else
    name = "off"
    vim.diagnostic.enable(true, { bufnr = buf })
    set_spell(buf, vim.b[buf].quire_spell_default and true or false)
  end
  vim.b[buf].quire_mode = name
  vim.cmd("redrawstatus")
  if (name == "draft" or name == "edit") and not hinted[name] then
    hinted[name] = true
    local hint = name == "draft" and "Quire draft · ,d to leave · :Quire for the menu"
      or "Quire edit · ,c checks · ,? explain · :Quire for the menu"
    local room = math.max(10, vim.v.echospace - 1)
    if vim.fn.strdisplaywidth(hint) > room then
      hint = vim.fn.strcharpart(hint, 0, room)
    end
    vim.api.nvim_echo({ { hint, "QuireMargin" } }, false, {})
  end
end

function M.toggle(buf, name)
  M.set(buf, M.current(buf) == name and "off" or name)
end

return M
