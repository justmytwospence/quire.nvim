local config = require("quire.config")

local M = {}

local function keyset()
  local keys = config.get().keys
  return type(keys) == "table" and keys or {}
end

--- A key as you would type it: <Leader> becomes the leader itself.
function M.display(name)
  local lhs = keyset()[name]
  if not lhs then
    return nil
  end
  local function shown(k)
    if k == nil then
      return "\\"
    end
    return k == " " and "<Space>" or k
  end
  lhs = lhs:gsub("<[Ll]eader>", function()
    return shown(vim.g.mapleader)
  end)
  lhs = lhs:gsub("<[Ll]ocal[Ll]eader>", function()
    return shown(vim.g.maplocalleader)
  end)
  return lhs
end

function M.apply(buf)
  local keys = keyset()
  local function map(name, rhs, desc)
    if keys[name] then
      vim.keymap.set("n", keys[name], rhs, { buffer = buf, silent = true, desc = "Quire: " .. desc })
    end
  end
  map("page", "<Cmd>Quire page<CR>", "writing page on/off")
  map("checks", "<Cmd>Quire checks<CR>", "prose checks on/off")
  map("define", "<Cmd>Quire define<CR>", "define the word")
end

return M
