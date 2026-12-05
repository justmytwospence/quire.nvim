local prose = require("quire.prose")

local T = {}

local function eq(a, b, msg)
  if not vim.deep_equal(a, b) then
    error((msg or "not equal") .. ": got " .. vim.inspect(a) .. ", want " .. vim.inspect(b), 2)
  end
end

local function scratch(lines)
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  return buf
end

function T.apply_sets_options_and_maps()
  local buf = scratch({ "Hello." })
  vim.wo.wrap = false
  prose.apply(buf)
  eq(vim.wo.wrap, true)
  eq(vim.wo.linebreak, true)
  eq(vim.bo[buf].textwidth, 0)
  eq(vim.wo.signcolumn, "no")
  eq(vim.fn.maparg(".", "i", false, true).buffer, 1)
  eq(vim.fn.maparg(".", "i", false, true).rhs, ".<C-g>u")
end

function T.to_sentences_splits_and_unwrap_reverses()
  local buf = scratch({ "One. Two? Three!" })
  prose.to_sentences(buf, 1, 1)
  eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "One.", "Two?", "Three!" })
  prose.unwrap(buf, 1, 3)
  eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "One. Two? Three!" })
end

function T.list_items_indent_continuations()
  local buf = scratch({ "- First one. Second one.", "", "1. Alpha. Beta." })
  prose.to_sentences(buf, 1, 3)
  eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "- First one.", "  Second one.", "", "1. Alpha.", "   Beta." })
end

function T.quotes_keep_prefix_and_headings_are_untouched()
  local buf = scratch({ "# Title. Sub.", "", "> Said it. Meant it." })
  prose.to_sentences(buf, 1, 3)
  eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "# Title. Sub.", "", "> Said it.", "> Meant it." })
end

return T
