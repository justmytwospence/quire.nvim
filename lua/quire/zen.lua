local config = require("quire.config")
local prose = require("quire.prose")

local M = {}

local state = {}

local function geometry()
  local cols = vim.o.columns
  local height = math.max(1, vim.o.lines - vim.o.cmdheight - 1)
  local width = math.min(config.get().zen.width, cols)
  return { cols = cols, height = height, width = width, col = math.floor((cols - width) / 2) }
end

function M.state(buf)
  return state[buf]
end

function M.has_margins(buf)
  local s = state[buf]
  return s ~= nil and (s.left ~= nil or s.right ~= nil)
end

function M.is_open(buf)
  local s = state[buf]
  return s ~= nil and vim.api.nvim_win_is_valid(s.win)
end

local function teardown(buf, from_closed)
  local s = state[buf]
  if not s then
    return
  end
  state[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_zen_" .. buf)
  local cursor
  if vim.api.nvim_win_is_valid(s.win) then
    cursor = vim.api.nvim_win_get_cursor(s.win)
  end
  if vim.api.nvim_win_is_valid(s.backdrop) then
    vim.api.nvim_win_close(s.backdrop, true)
  end
  vim.o.laststatus = s.saved.laststatus
  vim.o.showtabline = s.saved.showtabline
  if not from_closed and vim.api.nvim_win_is_valid(s.win) then
    vim.api.nvim_win_close(s.win, true)
  end
  local function restore()
    if vim.api.nvim_win_is_valid(s.source) then
      if vim.api.nvim_get_current_win() ~= s.source then
        vim.api.nvim_set_current_win(s.source)
      end
      if cursor and vim.api.nvim_win_get_buf(s.source) == buf then
        pcall(vim.api.nvim_win_set_cursor, s.source, cursor)
      end
    end
  end
  if from_closed then
    vim.schedule(restore)
  else
    restore()
  end
end

function M.open(buf, opts)
  if M.is_open(buf) then
    return
  end
  local source = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(source)
  local saved = { laststatus = vim.o.laststatus, showtabline = vim.o.showtabline }
  vim.o.laststatus = 3
  vim.o.showtabline = 0
  local g = geometry()

  local back_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[back_buf].bufhidden = "wipe"
  local backdrop = vim.api.nvim_open_win(back_buf, false, {
    relative = "editor", row = 0, col = 0, width = g.cols, height = g.height,
    focusable = false, style = "minimal", zindex = 40, noautocmd = true,
  })
  vim.wo[backdrop].winhighlight = "Normal:QuireBackdrop,NormalFloat:QuireBackdrop"

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", row = 0, col = g.col, width = g.width, height = g.height,
    style = "minimal", zindex = 50,
  })
  prose.window_options(win)
  vim.wo[win].winhighlight = "NormalFloat:Normal"
  pcall(vim.api.nvim_win_set_cursor, win, cursor)

  state[buf] = { source = source, backdrop = backdrop, win = win, saved = saved }
  local group = vim.api.nvim_create_augroup("quire_zen_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    pattern = tostring(win),
    callback = function()
      teardown(buf, true)
    end,
  })
  vim.api.nvim_create_autocmd("WinEnter", {
    group = group,
    callback = function()
      local cur = vim.api.nvim_get_current_win()
      if state[buf] and cur ~= state[buf].win and vim.api.nvim_win_get_config(cur).relative == "" then
        M.close(buf)
      end
    end,
  })
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      local s = state[buf]
      if not s then
        return
      end
      local ng = geometry()
      if vim.api.nvim_win_is_valid(s.backdrop) then
        vim.api.nvim_win_set_config(s.backdrop, { relative = "editor", row = 0, col = 0, width = ng.cols, height = ng.height })
      end
      if vim.api.nvim_win_is_valid(s.win) then
        vim.api.nvim_win_set_config(s.win, { relative = "editor", row = 0, col = ng.col, width = ng.width, height = ng.height })
      end
    end,
  })
end

function M.close(buf)
  teardown(buf, false)
end

function M.toggle(buf)
  if M.is_open(buf) then
    M.close(buf)
  else
    M.open(buf, { margins = vim.b[buf].quire_mode == "edit" and "full" or "quiet" })
  end
end

return M
