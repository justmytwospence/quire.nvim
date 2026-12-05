local M = {}

--- Rows (1-based, inclusive) visible in any window showing buf, widened by margin.
function M.visible_range(buf, margin)
  local last = vim.api.nvim_buf_line_count(buf)
  local first, bottom
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    local info = vim.fn.getwininfo(win)[1]
    if info then
      first = math.min(first or math.huge, info.topline)
      bottom = math.max(bottom or 0, info.botline)
    end
  end
  if not first then
    return 1, last
  end
  return math.max(1, first - (margin or 0)), math.min(last, bottom + (margin or 0))
end

--- Debounced function: later calls within ms replace earlier ones.
function M.debounce(ms, fn)
  local gen = 0
  return function(...)
    gen = gen + 1
    local mine = gen
    local args = { ... }
    vim.defer_fn(function()
      if mine == gen then
        fn(unpack(args))
      end
    end, ms)
  end
end

return M
