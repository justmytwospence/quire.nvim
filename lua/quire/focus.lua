local config = require("quire.config")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_focus")
M.ns = ns
local state = {}
local saved_scrolloff = {}

local function key(row, col)
  return row * 100000 + col
end

local function target(lines, row, col)
  local block = text.block_at(text.blocks(lines), row)
  if not block then
    return
  end
  if config.get().focus.scope ~= "sentence" then
    return block.first, 0, block.last, #lines[block.last]
  end
  local sentences = text.sentences(lines, block.first, block.last, block.kind)
  local c = key(row, col)
  local best, best_d
  for _, s in ipairs(sentences) do
    local a, b = key(s.srow, s.scol), key(s.erow, s.ecol)
    if c >= a and c <= b then
      best = s
      break
    end
    local d = math.min(math.abs(c - a), math.abs(c - b))
    if not best_d or d < best_d then
      best, best_d = s, d
    end
  end
  if best then
    return best.srow, best.scol, best.erow, best.ecol
  end
end

local function update(buf)
  if not state[buf] or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_buf(win) ~= buf then
    win = vim.fn.win_findbuf(buf)[1]
  end
  if not win then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(win)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local srow, scol, erow, ecol = target(lines, cursor[1], cursor[2])
  if not srow then
    return
  end
  local n = #lines
  if srow > 1 or scol > 0 then
    vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
      end_row = srow - 1, end_col = scol, hl_group = "QuireDim", priority = 10000, hl_eol = true,
    })
  end
  if erow < n or ecol < #lines[n] then
    vim.api.nvim_buf_set_extmark(buf, ns, erow - 1, ecol, {
      end_row = n - 1, end_col = #lines[n], hl_group = "QuireDim", priority = 10000, hl_eol = true,
    })
  end
end

function M.is_enabled(buf)
  return state[buf] ~= nil
end

function M.enable(buf)
  if state[buf] then
    return
  end
  state[buf] = true
  local debounced = view.debounce(30, update)
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "TextChanged", "TextChangedI" }, {
    group = vim.api.nvim_create_augroup("quire_focus_" .. buf, { clear = true }),
    buffer = buf,
    callback = function()
      debounced(buf)
    end,
  })
  update(buf)
end

function M.disable(buf)
  state[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_focus_" .. buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

function M.toggle(buf)
  if state[buf] then
    M.disable(buf)
  else
    M.enable(buf)
  end
end

function M.typewriter(buf, on)
  if on then
    saved_scrolloff[buf] = saved_scrolloff[buf] or {}
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      if saved_scrolloff[buf][win] == nil then
        saved_scrolloff[buf][win] = vim.wo[win].scrolloff
      end
      vim.wo[win].scrolloff = 999
    end
  else
    for win, value in pairs(saved_scrolloff[buf] or {}) do
      if vim.api.nvim_win_is_valid(win) then
        vim.wo[win].scrolloff = value
      end
    end
    saved_scrolloff[buf] = nil
  end
end

function M.typewriter_enabled(buf)
  return saved_scrolloff[buf] ~= nil
end

return M
