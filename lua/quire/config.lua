local M = {}

M.defaults = {
  filetypes = { "markdown", "text" },
  wrap = "soft", -- "soft" | "sentence" (gq = one sentence per line)
  -- Buffer-local keys in prose buffers; false for none. Everything else is in the :Quire menu.
  keys = { page = "<Leader>z", checks = "<LocalLeader>c", define = "K" },
  zen = { width = 80, height = 0.85, typewriter = true }, -- height: share of the screen, like Goyo
  focus = { scope = "sentence", dim_cterm = 244, dim_blend = 0.5 }, -- scope: "sentence" | "paragraph"
  goals = { daily = 500, day_starts_at = 4, stats_path = nil }, -- nil = stdpath("data") .. "/quire/stats.json"
  checks = {
    enabled = {
      rhythm = true, grammar = true, adverb = true, passive = true, hedge = true,
      filler = true, complex = true, wordy = true, cliche = true, redundant = true, expletive = true,
      opener = true, overused = true, sticky = true, monotony = true, typography = true, filter = false,
    },
    rhythm = { 4, 9, 17, 25 },
    overused = { min_count = 3, min_length = 4 },
    sticky = { ratio = 0.45, min_words = 10 },
    lookahead = 100,
    state_path = nil, -- nil = stdpath("data") .. "/quire/checks.json"
  },
  paragraphs = { long = 150, very_long = 250 },
  margins = { left = 16, right = 40, min_left = 5, min_right = 20, gap = 2, fallback = true },
  harper = { enabled = true, dialect = "American", severity = "information" },
  notes = {
    command = { "pi", "-p", "--no-session", "--no-tools", "--no-extensions", "--model", "sonnet", "--thinking", "off" },
    build_cmd = nil,
    max_notes = 8,
    timeout = 120000,
    style_file = vim.fn.expand("~/.config/quire/style.md"),
  },
  speech = {
    backend = "auto", -- "auto" | "kokoro" | "say"
    endpoint = "http://127.0.0.1:8791",
    model = "mlx-community/Kokoro-82M-bf16",
    voice = "af_heart",
    speed = 1.0,
    server_cmd = {
      "uvx", "--python", "3.12", "--from", "mlx-audio[server]==0.6.8",
      "--with", "misaki[en]", "--with", "pip",
      "mlx_audio.server", "--host", "127.0.0.1", "--port", "8791",
    },
    start_timeout = 300000,
    idle_shutdown = 600000,
    prefetch = 2,
    say_voice = nil,
    player = nil,
  },
  snapshots = { dir = nil, auto_interval = 1800, auto_keep = 48 }, -- seconds; dir nil = stdpath("data") .. "/quire/snapshots"
}

local current = vim.deepcopy(M.defaults)

function M.set(cfg)
  current = cfg
end

function M.get()
  return current
end

return M
