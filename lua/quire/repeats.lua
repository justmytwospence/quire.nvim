local config = require("quire.config")
local stopwords = require("quire.stopwords")
local text = require("quire.text")
local view = require("quire.view")

local M = {}

local ns = vim.api.nvim_create_namespace("quire_repeats")
M.ns = ns

--- Overused words per block: { {row, scol, ecol, word} } (pure).
function M.analyze(lines, first, last)
  local cfg = config.get().repeats
  local marks = {}
  for _, b in ipairs(text.blocks(lines)) do
    if b.kind ~= "heading" and b.last >= first and b.first <= last then
      local counts, found = {}, {}
      for row = b.first, b.last do
        local p = text.prefix_len(lines[row], b.kind, row == b.first)
        for _, w in ipairs(text.words(lines[row]:sub(p + 1))) do
          local lw = w.word:lower()
          if #lw >= cfg.min_length and not stopwords[lw] then
            counts[lw] = (counts[lw] or 0) + 1
            found[#found + 1] = { row = row, scol = p + w.s, ecol = p + w.e, word = lw }
          end
        end
      end
      for _, f in ipairs(found) do
        if counts[f.word] >= cfg.min_count then
          marks[#marks + 1] = f
        end
      end
    end
  end
  return marks
end

function M.render(buf)
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  local first, last = view.visible_range(buf, config.get().readability.margin)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, m in ipairs(M.analyze(lines, first, last)) do
    vim.api.nvim_buf_set_extmark(buf, ns, m.row - 1, m.scol, {
      end_col = m.ecol, hl_group = "QuireRepeat", priority = 94,
    })
  end
end

local enabled = {}

function M.is_enabled(buf)
  return enabled[buf] == true
end

function M.enable(buf)
  if enabled[buf] then
    return
  end
  enabled[buf] = true
  local debounced = view.debounce(150, function()
    if enabled[buf] then
      M.render(buf)
    end
  end)
  local group = vim.api.nvim_create_augroup("quire_repeats_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd({ "TextChanged", "InsertLeave" }, { group = group, buffer = buf, callback = debounced })
  vim.api.nvim_create_autocmd("WinScrolled", { group = group, callback = debounced })
  M.render(buf)
end

function M.disable(buf)
  enabled[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, "quire_repeats_" .. buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

function M.toggle(buf)
  if enabled[buf] then
    M.disable(buf)
  else
    M.enable(buf)
  end
end

return M
