local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local goals = require("quire.goals")

local T = {}

local NOON = os.time({ year = 2026, month = 12, day = 5, hour = 12 })

local function setup(name)
  local path = H.tmp(name)
  quire.setup({ harper = { enabled = false }, goals = { stats_path = path, daily = 100 }, snapshots = { dir = H.tmp(name .. "-snaps") } })
  goals._now = function()
    return NOON
  end
  goals._reset()
  return path
end

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return vim.json.decode(s)
end

function T.logs_net_words_on_save()
  local path = setup("goals1.json")
  local buf = H.scratch({ "one two three" }, "markdown")
  H.eq(vim.b[buf].quire_logged, 3)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "one two three four five six seven eight" })
  goals.log(buf)
  H.eq(read(path).days[goals.today()].words, 5)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "one two three four five six" })
  goals.log(buf)
  H.eq(read(path).days[goals.today()].words, 3)
end

function T.day_starts_at_four()
  setup("goals2.json")
  goals._now = function()
    return os.time({ year = 2026, month = 12, day = 5, hour = 3 })
  end
  H.eq(goals.today(), "2026-12-04")
  goals._now = function()
    return NOON
  end
  H.eq(goals.today(), "2026-12-05")
end

local function write_days(path, days)
  local f = assert(io.open(path, "wb"))
  f:write(vim.json.encode({ version = 1, days = days }))
  f:close()
  goals._reset()
end

function T.streak_counts_consecutive_days()
  local path = setup("goals3.json")
  write_days(path, {
    [goals.date_back(0)] = { words = 120 },
    [goals.date_back(1)] = { words = 150 },
    [goals.date_back(2)] = { words = 50 },
  })
  local streak = goals.streak()
  H.eq(streak, 2)
  write_days(path, {
    [goals.date_back(0)] = { words = 40 },
    [goals.date_back(1)] = { words = 150 },
  })
  H.eq((goals.streak()), 1)
end

function T.invalid_stats_file_is_set_aside()
  local path = setup("goals4.json")
  local f = assert(io.open(path, "wb"))
  f:write("{not json")
  f:close()
  goals._reset()
  H.eq(goals.words_on(), 0)
  H.eq(vim.uv.fs_stat(path .. ".bad") ~= nil, true)
end

function T.status_text()
  local path = setup("goals5.json")
  write_days(path, { [goals.date_back(0)] = { words = 120 } })
  local buf = H.scratch({ "one two three" }, "markdown")
  vim.api.nvim_set_current_buf(buf)
  H.eq(goals.status(), "120/100 words · 1d streak")
  H.eq(quire.statusline(), "120/100 words · 1d streak")
end

return T
