local config = require("quire.config")

local M = {}

local function matches(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return false
  end
  return vim.tbl_contains(config.get().filetypes, vim.bo[buf].filetype)
end

function M.setup(opts)
  config.set(vim.tbl_deep_extend("force", config.defaults, opts or {}))
  local cfg = config.get()
  require("quire.highlights").define()

  local group = vim.api.nvim_create_augroup("quire", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = cfg.filetypes,
    callback = function(args)
      M.attach(args.buf)
    end,
  })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      require("quire.highlights").define()
    end,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      if package.loaded["quire.speech"] then
        require("quire.speech").shutdown()
      end
    end,
  })

  if cfg.harper.enabled then
    require("quire.harper").setup()
  end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      M.attach(buf)
    end
  end
end

function M.attach(buf)
  if vim.b[buf].quire_attached or not matches(buf) then
    return
  end
  vim.b[buf].quire_attached = true
  vim.b[buf].quire_spell_default = vim.wo.spell
  vim.b[buf].quire_mode = "off"
  require("quire.prose").apply(buf)
  require("quire.goals").attach(buf)
  require("quire.snapshots").attach(buf)
  if config.get().keys then
    require("quire.keys").apply(buf)
  end
end

function M.statusline()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.b[buf].quire_attached then
    return ""
  end
  local s = require("quire.goals").status()
  local mode = vim.b[buf].quire_mode
  if mode == "draft" then
    return "DRAFT " .. s
  elseif mode == "edit" then
    return "EDIT " .. s
  end
  return s
end

function M.mode(buf, name)
  require("quire.modes").set(buf, name)
end

return M
