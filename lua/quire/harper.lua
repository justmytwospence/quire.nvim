local config = require("quire.config")

local M = { available = false }

function M.setup()
  if vim.fn.executable("harper-ls") == 0 then
    M.available = false
    return
  end
  local cfg = config.get()
  vim.lsp.config("quire_harper", {
    cmd = { "harper-ls", "--stdio" },
    filetypes = cfg.filetypes,
    root_markers = { ".git" },
    settings = {
      ["harper-ls"] = {
        dialect = cfg.harper.dialect,
        diagnosticSeverity = cfg.harper.severity,
        linters = { LongSentences = false },
        markdown = { IgnoreLinkTitle = true },
      },
    },
  })
  vim.lsp.enable("quire_harper")
  M.available = true
end

return M
