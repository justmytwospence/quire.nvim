local config = require("quire.config")
local text = require("quire.text")

local M = {}

local function window_options(win)
  if not vim.api.nvim_win_is_valid(win) then
    return
  end
  -- Local to this buffer in this window, so code buffers opened here later keep their own.
  local function set(name, value)
    vim.api.nvim_set_option_value(name, value, { scope = "local", win = win })
  end
  set("wrap", true)
  set("linebreak", true)
  set("breakindent", true)
  set("breakindentopt", "list:-1")
  -- No sign column in prose: grammar hints show as underlines, not "I" markers.
  set("signcolumn", "no")
end
M.window_options = window_options

function M.apply(buf)
  local group = vim.api.nvim_create_augroup("quire_prose_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    buffer = buf,
    callback = function()
      window_options(vim.api.nvim_get_current_win())
    end,
  })
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    window_options(win)
  end

  vim.bo[buf].textwidth = 0
  vim.bo[buf].wrapmargin = 0
  local fo = vim.bo[buf].formatoptions:gsub("[tac]", "")
  for _, flag in ipairs({ "n", "1", "j" }) do
    if not fo:find(flag, 1, true) then
      fo = fo .. flag
    end
  end
  vim.bo[buf].formatoptions = fo
  vim.bo[buf].spelllang = "en_us"

  for _, ch in ipairs({ ".", "!", "?", ",", ";", ":" }) do
    vim.keymap.set("i", ch, ch .. "<C-g>u", { buffer = buf, noremap = true, desc = "quire undo break" })
  end

  if config.get().wrap == "sentence" then
    vim.bo[buf].formatexpr = "v:lua.require'quire.prose'.formatexpr()"
  end
end

local function rewrite(buf, l1, l2, one_line)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local blocks = text.blocks(lines)
  for i = #blocks, 1, -1 do
    local b = blocks[i]
    if b.kind ~= "heading" and b.last >= l1 and b.first <= l2 then
      local sentences = text.sentences(lines, b.first, b.last, b.kind)
      if #sentences > 0 then
        local first = lines[b.first]
        local marker, indent
        if b.kind == "list" then
          marker = first:sub(1, text.prefix_len(first, "list", true))
          indent = string.rep(" ", #marker)
        elseif b.kind == "quote" then
          marker = first:match("^%s*>[%s>]*") or "> "
          if not marker:match("%s$") then
            marker = marker .. " "
          end
          indent = marker
        else
          marker = first:match("^%s*")
          indent = marker
        end
        local parts = {}
        for _, s in ipairs(sentences) do
          parts[#parts + 1] = (s.text:gsub("%s*\n%s*", " "))
        end
        local out = {}
        if one_line then
          out[1] = marker .. table.concat(parts, " ")
        else
          for k, part in ipairs(parts) do
            out[k] = (k == 1 and marker or indent) .. part
          end
        end
        vim.api.nvim_buf_set_lines(buf, b.first - 1, b.last, false, out)
      end
    end
  end
end

--- Rewrite the paragraphs, list items and quotes in rows l1..l2 as one sentence per line.
function M.to_sentences(buf, l1, l2)
  rewrite(buf == 0 and vim.api.nvim_get_current_buf() or buf, l1, l2, false)
end

--- Join each block in rows l1..l2 back into a single line.
function M.unwrap(buf, l1, l2)
  rewrite(buf == 0 and vim.api.nvim_get_current_buf() or buf, l1, l2, true)
end

function M.formatexpr()
  local l1 = vim.v.lnum
  M.to_sentences(0, l1, l1 + vim.v.count - 1)
  return 0
end

return M
