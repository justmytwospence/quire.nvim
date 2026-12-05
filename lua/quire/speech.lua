local config = require("quire.config")
local text = require("quire.text")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_speech")
M.ns = ns

local run -- the active read: { items, synth, handles, i, backend, buf, waiting }
local generation = 0
local server = { proc = nil }
local idle_timer
local warned = false

--- Plain speakable text from a markdown sentence (pure).
function M.clean(s)
  s = s:gsub("!%b[]%b()", "")
  s = s:gsub("%[([^%]]*)%]%b()", "%1")
  s = s:gsub("%[%^[^%]]+%]", "")
  s = s:gsub("`([^`]*)`", "%1")
  s = s:gsub("%*+", "")
  s = s:gsub("^_+", ""):gsub("_+$", "")
  s = s:gsub("(%W)_+(%w)", "%1%2"):gsub("(%w)_+(%W)", "%1%2")
  s = s:gsub("<[^>]+>", "")
  s = s:gsub("^%s*#+%s+", "")
  s = s:gsub("^%s*[-+]%s+", "")
  s = s:gsub("^%s*%d+[.)]%s+", "")
  s = s:gsub("^%s*>[%s>]*", "")
  s = s:gsub("%s+", " ")
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function kill(handle)
  if handle and handle.kill then
    pcall(handle.kill, handle, 15)
  end
end

local function check_server(cb)
  local cfg = config.get().speech
  vim.system({ "curl", "-sf", "-m", "1", cfg.endpoint .. "/v1/models" }, {}, function(res)
    vim.schedule(function()
      cb(res.code == 0)
    end)
  end)
end

local function start_server()
  local cfg = config.get().speech
  local log = vim.fn.stdpath("log") .. "/quire-tts.log"
  vim.fn.mkdir(vim.fn.fnamemodify(log, ":h"), "p")
  local cmd = { "sh", "-c", 'exec "$@" >>"$0" 2>&1', log }
  vim.list_extend(cmd, cfg.server_cmd)
  vim.notify("Quire: starting the speech server (the first run installs it)…")
  server.proc = vim.system(cmd, {}, function()
    server.proc = nil
  end)
end

local function arm_idle_timer()
  local ms = config.get().speech.idle_shutdown
  if idle_timer then
    idle_timer:stop()
    idle_timer:close()
  end
  idle_timer = vim.uv.new_timer()
  idle_timer:start(
    ms,
    0,
    vim.schedule_wrap(function()
      if server.proc then
        kill(server.proc)
        server.proc = nil
      end
    end)
  )
end

local function ensure_backend(token, cb)
  local cfg = config.get().speech
  if cfg.backend == "say" then
    return cb("say")
  end
  local function fallback(reason)
    if cfg.backend == "auto" and vim.fn.executable("say") == 1 then
      if not warned then
        warned = true
        vim.notify("Quire: Kokoro unavailable, using say")
      end
      cb("say")
    else
      vim.notify("Quire: Kokoro unavailable: " .. reason, vim.log.levels.ERROR)
    end
  end
  check_server(function(up)
    if token ~= generation then
      return
    end
    if up then
      return cb("kokoro")
    end
    if not server.proc then
      if vim.fn.executable(cfg.server_cmd[1]) == 0 then
        return fallback(cfg.server_cmd[1] .. " not found")
      end
      start_server()
    end
    local waited = 0
    local function poll()
      vim.defer_fn(function()
        if token ~= generation then
          return
        end
        check_server(function(ok)
          if token ~= generation then
            return
          end
          if ok then
            return cb("kokoro")
          end
          waited = waited + 500
          if not server.proc then
            return fallback("the server exited (see " .. vim.fn.stdpath("log") .. "/quire-tts.log)")
          elseif waited >= cfg.start_timeout then
            return fallback("the server did not start in time")
          end
          poll()
        end)
      end, 500)
    end
    poll()
  end)
end

--- Synthesise one item; cb(path, err). Overridable in tests.
function M._synth(item, cb)
  local cfg = config.get().speech
  if not run or run.backend ~= "kokoro" then
    cb(nil, nil)
    return
  end
  local path = vim.fn.tempname() .. ".wav"
  local body = vim.json.encode({
    model = cfg.model, input = item.text, voice = cfg.voice, speed = cfg.speed,
    response_format = "wav", lang_code = "a",
  })
  return vim.system({
    "curl", "-sS", "-f", "-m", "120", "-X", "POST", cfg.endpoint .. "/v1/audio/speech",
    "-H", "Content-Type: application/json", "--data-binary", "@-", "-o", path,
  }, { stdin = body, text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        os.remove(path)
        cb(nil, (res.stderr or ""):match("[^\n]+") or ("curl exit " .. res.code))
      else
        cb(path)
      end
    end)
  end)
end

--- Play one item; cb() when it ends. Overridable in tests.
function M._play(item, path, cb)
  local cfg = config.get().speech
  local cmd, opts
  if path then
    local player = cfg.player
    if not player then
      for _, p in ipairs({ "afplay", "paplay", "aplay" }) do
        if vim.fn.executable(p) == 1 then
          player = p
          break
        end
      end
    end
    if not player then
      vim.notify("Quire: no audio player found", vim.log.levels.ERROR)
      cb()
      return
    end
    cmd = type(player) == "table" and vim.deepcopy(player) or { player }
    cmd[#cmd + 1] = path
    opts = {}
  else
    cmd = { "say" }
    if cfg.say_voice then
      vim.list_extend(cmd, { "-v", cfg.say_voice })
    end
    vim.list_extend(cmd, { "-r", tostring(math.floor(175 * cfg.speed + 0.5)), "-f", "-" })
    opts = { stdin = item.text }
  end
  return vim.system(cmd, opts, function()
    vim.schedule(cb)
  end)
end

local function finish(st)
  if run == st then
    vim.api.nvim_buf_clear_namespace(st.buf, ns, 0, -1)
    run = nil
  end
end

local play_current

local function ensure_synth(st, j)
  if j > #st.items or st.synth[j] then
    return
  end
  local rec = { done = false }
  st.synth[j] = rec
  local handle = M._synth(st.items[j], function(path, err)
    rec.done, rec.path, rec.err = true, path, err
    if run == st and st.waiting == j then
      st.waiting = nil
      play_current(st)
    end
  end)
  if handle then
    st.handles[#st.handles + 1] = handle
  end
end

play_current = function(st)
  if run ~= st then
    return
  end
  local i = st.i
  if i > #st.items then
    return finish(st)
  end
  for j = i, i + config.get().speech.prefetch do
    ensure_synth(st, j)
  end
  local rec = st.synth[i]
  if not rec.done then
    st.waiting = i
    return
  end
  if rec.err then
    vim.notify("Quire: speech failed: " .. rec.err, vim.log.levels.ERROR)
    return M.stop()
  end
  local item = st.items[i]
  vim.api.nvim_buf_clear_namespace(st.buf, ns, 0, -1)
  pcall(vim.api.nvim_buf_set_extmark, st.buf, ns, item.srow - 1, item.scol, {
    end_row = item.erow - 1, end_col = item.ecol, hl_group = "QuireSpeaking", priority = 200,
  })
  local handle = M._play(item, rec.path, function()
    if rec.path then
      os.remove(rec.path)
    end
    if run ~= st then
      return
    end
    st.i = i + 1
    play_current(st)
  end)
  st.playing = handle
end

function M.stop()
  generation = generation + 1
  local st = run
  run = nil
  if st then
    for _, h in ipairs(st.handles) do
      kill(h)
    end
    kill(st.playing)
    for _, rec in pairs(st.synth) do
      if rec.path then
        os.remove(rec.path)
      end
    end
    if vim.api.nvim_buf_is_valid(st.buf) then
      vim.api.nvim_buf_clear_namespace(st.buf, ns, 0, -1)
    end
  end
end

function M.shutdown()
  M.stop()
  if server.proc then
    kill(server.proc)
    server.proc = nil
  end
end

--- Read rows l1..l2 of buf aloud, one sentence at a time.
function M.read(buf, l1, l2)
  M.stop()
  local token = generation
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local items = {}
  for _, b in ipairs(text.blocks(lines)) do
    if b.last >= l1 and b.first <= l2 then
      for _, s in ipairs(text.sentences(lines, b.first, b.last, b.kind)) do
        local t = M.clean((s.text:gsub("\n", " ")))
        if t ~= "" then
          items[#items + 1] = { srow = s.srow, scol = s.scol, erow = s.erow, ecol = s.ecol, text = t }
        end
      end
    end
  end
  if #items == 0 then
    vim.notify("Quire: nothing to read")
    return
  end
  ensure_backend(token, function(backend)
    if token ~= generation then
      return
    end
    local st = { items = items, synth = {}, handles = {}, i = 1, backend = backend, buf = buf }
    run = st
    if backend == "kokoro" then
      arm_idle_timer()
    end
    play_current(st)
  end)
end

return M
