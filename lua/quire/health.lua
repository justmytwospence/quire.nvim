local M = {}

function M.check()
  local h = vim.health
  h.start("quire.nvim")

  if vim.fn.has("nvim-0.12") == 1 then
    h.ok("Neovim >= 0.12")
  else
    h.error("Neovim 0.12 or newer is required")
  end

  if vim.fn.executable("harper-ls") == 1 then
    h.ok("harper-ls found (grammar in edit mode)")
  else
    h.warn("harper-ls not found; edit mode falls back to Vim spell", "brew install harper")
  end

  if vim.fn.executable("curl") == 1 then
    h.ok("curl found")
  else
    h.error("curl not found (speech and synonyms need it)")
  end

  if vim.fn.has("mac") == 1 then
    for _, tool in ipairs({ "swiftc", "afplay", "say" }) do
      if vim.fn.executable(tool) == 1 then
        h.ok(tool .. " found")
      else
        h.warn(tool .. " not found")
      end
    end
  end

  local cfg = require("quire.config").get()
  if vim.fn.executable(cfg.speech.server_cmd[1]) == 1 then
    h.ok(cfg.speech.server_cmd[1] .. " found (Kokoro speech server)")
  else
    h.warn(cfg.speech.server_cmd[1] .. " not found; reading aloud falls back to say")
  end
  local reachable = vim.system({ "curl", "-sf", "-m", "1", cfg.speech.endpoint .. "/v1/models" }):wait().code == 0
  h.info("speech server " .. (reachable and "is running" or "is not running (starts on first read)"))

  local exe = (cfg.notes.build_cmd and "custom build_cmd") or cfg.notes.command[1]
  if cfg.notes.build_cmd or vim.fn.executable(cfg.notes.command[1]) == 1 then
    h.ok("notes command: " .. exe)
  else
    h.warn("notes command not found: " .. exe)
  end

  local dir = cfg.goals.stats_path and vim.fn.fnamemodify(cfg.goals.stats_path, ":h") or (vim.fn.stdpath("data") .. "/quire")
  vim.fn.mkdir(dir, "p")
  if vim.fn.filewritable(dir) == 2 then
    h.ok("stats directory writable: " .. dir)
  else
    h.error("stats directory not writable: " .. dir)
  end
end

return M
