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
  -- Harper publishes diagnostics whenever it likes; keep them hidden unless checks are on.
  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    group = group,
    callback = function(args)
      if vim.b[args.buf] and vim.b[args.buf].quire_attached then
        require("quire.annotate").apply_grammar(args.buf)
      end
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
  vim.b[buf].quire_page = false
  vim.b[buf].quire_checks = false
  require("quire.prose").apply(buf)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_set_option_value("spell", false, { scope = "local", win = win })
  end
  require("quire.goals").attach(buf)
  require("quire.snapshots").attach(buf)
  if config.get().keys ~= false then
    require("quire.keys").apply(buf)
  end
end

function M.statusline()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.b[buf].quire_attached then
    return ""
  end
  local s = require("quire.goals").status()
  if vim.b[buf].quire_checks then
    s = s .. " · checks"
  end
  return s
end

--- Turn the writing page on or off for a buffer.
function M.page(buf, on)
  require("quire.modes").set_page(buf, on)
end

--- Turn the prose checks on or off for a buffer.
function M.checks(buf, on)
  require("quire.modes").set_checks(buf, on)
end

return M
