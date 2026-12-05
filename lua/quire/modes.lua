local config = require("quire.config")

local M = {}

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
  zen.close(buf)
  focus.disable(buf)
  focus.typewriter(buf, false)
  require("quire.readability").disable(buf)
  require("quire.repeats").disable(buf)
  local harper = require("quire.harper")

  if name == "draft" then
    zen.open(buf)
    focus.enable(buf)
    if config.get().zen.typewriter then
      focus.typewriter(buf, true)
    end
    vim.diagnostic.enable(false, { bufnr = buf })
    set_spell(buf, false)
  elseif name == "edit" then
    vim.diagnostic.enable(true, { bufnr = buf })
    require("quire.readability").enable(buf)
    require("quire.repeats").enable(buf)
    set_spell(buf, not harper.available)
  else
    name = "off"
    vim.diagnostic.enable(true, { bufnr = buf })
    set_spell(buf, vim.b[buf].quire_spell_default and true or false)
  end
  vim.b[buf].quire_mode = name
  vim.cmd("redrawstatus")
end

function M.toggle(buf, name)
  M.set(buf, M.current(buf) == name and "off" or name)
end

return M
