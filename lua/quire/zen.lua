local config = require("quire.config")
local prose = require("quire.prose")

local M = {}

local state = {}

--- Where the text and its margins go: the text is always centred, like Goyo, and each
--- margin takes what fits beside it. margins: nil, "quiet" or "full". Pure.
function M.layout(columns, width, m, margins)
  local W = math.min(width, math.max(20, columns - 4))
  local col = math.floor((columns - W) / 2)
  local out = { col = col, width = W }
  if not margins then
    return out
  end
  local lw = math.min(m.left, col - m.gap)
  if lw >= m.min_left then
    out.left = { col = col - m.gap - lw, width = lw }
  end
  local rcol = col + W + m.gap
  local rw = math.min(m.right, columns - rcol)
  if rw >= m.min_right then
    out.right = { col = rcol, width = rw }
  end
  return out
end

--- Rows the page uses: a share of the screen, centred vertically. Pure.
function M.vertical(lines, cmdheight, share)
  local avail = math.max(1, lines - cmdheight - 1)
  local height = math.max(1, math.min(avail, math.floor(avail * share + 0.5)))
  return math.floor((avail - height) / 2), height
end

local function text_height()
  return math.max(1, vim.o.lines - vim.o.cmdheight - 1)
end

local function page_rows()
  return M.vertical(vim.o.lines, vim.o.cmdheight, config.get().zen.height or 1)
end

local function current_layout(margins)
  return M.layout(vim.o.columns, config.get().zen.width, config.get().margins, margins)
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

local function open_margin(spec, row, height)
  local mbuf = vim.api.nvim_create_buf(false, true)
  vim.bo[mbuf].bufhidden = "wipe"
  local win = vim.api.nvim_open_win(mbuf, false, {
    relative = "editor", row = row, col = spec.col, width = spec.width, height = height,
    focusable = false, style = "minimal", zindex = 45, noautocmd = true,
  })
  vim.wo[win].winhighlight = "Normal:QuireBackdrop,NormalFloat:QuireBackdrop"
  return { win = win, buf = mbuf, width = spec.width }
end

local function close_margin(margin)
  if margin and vim.api.nvim_win_is_valid(margin.win) then
    vim.api.nvim_win_close(margin.win, true)
  end
end

-- Positions every window of an open page from the current layout.
local function place(buf)
  local s = state[buf]
  if not s then
    return
  end
  local L = current_layout(s.margins)
  local row, height = page_rows()
  if vim.api.nvim_win_is_valid(s.backdrop) then
    vim.api.nvim_win_set_config(s.backdrop, { relative = "editor", row = 0, col = 0, width = vim.o.columns, height = text_height() })
  end
  if vim.api.nvim_win_is_valid(s.win) then
    vim.api.nvim_win_set_config(s.win, { relative = "editor", row = row, col = L.col, width = L.width, height = height })
  end
  for _, side in ipairs({ "left", "right" }) do
    local spec, margin = L[side], s[side]
    if spec and margin and vim.api.nvim_win_is_valid(margin.win) then
      vim.api.nvim_win_set_config(margin.win, { relative = "editor", row = row, col = spec.col, width = spec.width, height = height })
      margin.width = spec.width
    elseif spec and s.margins then
      s[side] = open_margin(spec, row, height)
    elseif margin then
      close_margin(margin)
      s[side] = nil
    end
  end
  local margins = require("quire.margins")
  if s.margins and (s.left or s.right) and not s.margins_attached then
    margins.attach(buf)
    s.margins_attached = true
  end
  margins.render(buf)
end

local function teardown(buf, from_closed)
  local s = state[buf]
  if not s then
    return
  end
  state[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_zen_" .. buf)
  require("quire.margins").detach(buf, s)
  local cursor
  if vim.api.nvim_win_is_valid(s.win) then
    cursor = vim.api.nvim_win_get_cursor(s.win)
  end
  if vim.api.nvim_win_is_valid(s.backdrop) then
    vim.api.nvim_win_close(s.backdrop, true)
  end
  close_margin(s.left)
  close_margin(s.right)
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
    vim.schedule(function()
      restore()
      require("quire.modes").page_closed(buf)
    end)
  else
    restore()
  end
end

function M.open(buf, opts)
  if M.is_open(buf) then
    return
  end
  local margins = opts and opts.margins or nil
  local source = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(source)
  local saved = { laststatus = vim.o.laststatus, showtabline = vim.o.showtabline }
  vim.o.laststatus = 3
  vim.o.showtabline = 0
  local L = current_layout(margins)
  local row, height = page_rows()

  local back_buf = vim.api.nvim_create_buf(false, true)
  vim.bo[back_buf].bufhidden = "wipe"
  local backdrop = vim.api.nvim_open_win(back_buf, false, {
    relative = "editor", row = 0, col = 0, width = vim.o.columns, height = text_height(),
    focusable = false, style = "minimal", zindex = 40, noautocmd = true,
  })
  vim.wo[backdrop].winhighlight = "Normal:QuireBackdrop,NormalFloat:QuireBackdrop"

  local left = L.left and open_margin(L.left, row, height) or nil
  local right = L.right and open_margin(L.right, row, height) or nil

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", row = row, col = L.col, width = L.width, height = height,
    style = "minimal", zindex = 50,
  })
  prose.window_options(win)
  vim.wo[win].statuscolumn = ""
  vim.wo[win].winhighlight = "NormalFloat:Normal"
  pcall(vim.api.nvim_win_set_cursor, win, cursor)

  state[buf] = {
    source = source, backdrop = backdrop, win = win, saved = saved, margins = margins, left = left, right = right,
  }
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
      place(buf)
    end,
  })
  if margins and (left or right) then
    local m = require("quire.margins")
    m.attach(buf)
    state[buf].margins_attached = true
    m.render(buf)
    vim.defer_fn(function()
      m.render(buf)
    end, 20)
  end
end

function M.close(buf)
  teardown(buf, false)
end

--- Switch an open page's margins between "quiet" and "full".
function M.set_margins(buf, mode)
  local s = state[buf]
  if not s or s.margins == mode then
    return
  end
  s.margins = mode
  place(buf)
end

return M
