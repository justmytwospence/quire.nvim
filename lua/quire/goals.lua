local config = require("quire.config")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

M._now = os.time

local cache = { at = 0, data = nil }

function M._reset()
  cache = { at = 0, data = nil }
end

local function stats_path()
  return config.get().goals.stats_path or (vim.fn.stdpath("data") .. "/quire/stats.json")
end

local function read_file(p)
  local f = io.open(p, "rb")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

local function fresh()
  return { version = 1, days = vim.empty_dict() }
end

local function load(force)
  local now = vim.uv.now()
  if not force and cache.data and now - cache.at < 2000 then
    return cache.data
  end
  local p = stats_path()
  local raw = read_file(p)
  local data
  if raw then
    local ok, decoded = pcall(vim.json.decode, raw)
    if ok and type(decoded) == "table" then
      data = decoded
    else
      vim.uv.fs_rename(p, p .. ".bad")
    end
  end
  data = data or fresh()
  if data.goal == vim.NIL then
    data.goal = nil
  end
  data.days = data.days or {}
  cache.data, cache.at = data, now
  return data
end

local function save(data)
  local p = stats_path()
  vim.fn.mkdir(vim.fn.fnamemodify(p, ":h"), "p")
  local tmp = p .. ".tmp"
  local f = assert(io.open(tmp, "wb"))
  f:write(vim.json.encode(data))
  f:close()
  assert(vim.uv.fs_rename(tmp, p))
  cache.data, cache.at = data, vim.uv.now()
end

local function base_time()
  return M._now() - config.get().goals.day_starts_at * 3600
end

--- Date string i days before the current writing day.
function M.date_back(i)
  local d = os.date("*t", base_time())
  local noon = os.time({ year = d.year, month = d.month, day = d.day, hour = 12 })
  return os.date("%Y-%m-%d", noon - i * 86400), noon - i * 86400
end

function M.today()
  return (M.date_back(0))
end

local function count(buf, force)
  if not force and vim.b[buf].quire_count then
    return vim.b[buf].quire_count
  end
  local n = text.count_words(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
  vim.b[buf].quire_count = n
  return n
end

function M.attach(buf)
  vim.b[buf].quire_logged = count(buf, true)
  local refresh = view.debounce(500, function()
    if vim.api.nvim_buf_is_valid(buf) then
      count(buf, true)
      vim.cmd("redrawstatus")
    end
  end)
  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = vim.api.nvim_create_augroup("quire_goals_" .. buf, { clear = true }),
    buffer = buf,
    callback = refresh,
  })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = "quire_goals_" .. buf,
    buffer = buf,
    callback = function()
      M.log(buf)
    end,
  })
end

function M.log(buf)
  local n = count(buf, true)
  local delta = n - (vim.b[buf].quire_logged or n)
  if delta == 0 then
    return
  end
  local data = load(true)
  local today = M.today()
  local day = data.days[today] or { words = 0, files = {} }
  day.files = day.files or {}
  local path = vim.api.nvim_buf_get_name(buf)
  day.words = math.max(0, (day.words or 0) + delta)
  day.files[path] = (day.files[path] or 0) + delta
  data.days[today] = day
  save(data)
  vim.b[buf].quire_logged = n
end

function M.goal()
  return load().goal or config.get().goals.daily
end

function M.set_goal(n)
  local data = load(true)
  data.goal = n
  save(data)
end

--- Words written on a day (default today), as saved.
function M.words_on(date)
  local day = load().days[date or M.today()]
  return day and day.words or 0
end

--- Current streak (today counts once the goal is met) and the best streak ever.
function M.streak()
  local data = load()
  local goal = M.goal()
  local function met(date)
    local day = data.days[date]
    return day and (day.words or 0) >= goal
  end
  local streak = met(M.today()) and 1 or 0
  local i = 1
  while met((M.date_back(i))) do
    streak = streak + 1
    i = i + 1
  end
  local dates = vim.tbl_keys(data.days)
  table.sort(dates)
  local best, run, prev = 0, 0, nil
  for _, date in ipairs(dates) do
    if met(date) then
      local y, m, d = date:match("^(%d+)-(%d+)-(%d+)$")
      local t = os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
      if prev and math.abs(t - prev - 86400) < 7200 then
        run = run + 1
      else
        run = 1
      end
      prev = t
      best = math.max(best, run)
    end
  end
  return streak, math.max(best, streak)
end

--- The last n writing days, oldest first: { {date, label, words} }.
function M.recent(n)
  local out = {}
  for i = n - 1, 0, -1 do
    local date, t = M.date_back(i)
    out[#out + 1] = { date = date, label = os.date("%a %m-%d", t), words = M.words_on(date) }
  end
  return out
end

function M.status()
  local buf = vim.api.nvim_get_current_buf()
  local unsaved = (vim.b[buf].quire_count or 0) - (vim.b[buf].quire_logged or 0)
  local streak = M.streak()
  local s = string.format("%d/%d words", math.max(0, M.words_on() + unsaved), M.goal())
  if streak > 0 then
    s = s .. string.format(" · %dd streak", streak)
  end
  return s
end

return M
