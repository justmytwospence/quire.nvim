local M = {}

M.defaults = {
  filetypes = { "markdown", "text" },
  wrap = "soft", -- "soft" | "sentence" (gq = one sentence per line)
  keys = true,
  zen = { width = 80, typewriter = true },
  focus = { scope = "sentence" }, -- "sentence" | "paragraph"
  goals = { daily = 500, day_starts_at = 4, stats_path = nil }, -- nil = stdpath("data") .. "/quire/stats.json"
  readability = {
    hard = 10,
    very_hard = 14,
    min_words = 10,
    long = 25,
    very_long = 35,
    paragraph_grade = true,
    margin = 100,
  },
  repeats = { min_count = 3, min_length = 4 },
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
