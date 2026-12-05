local H = {}

function H.eq(a, b, msg)
  if not vim.deep_equal(a, b) then
    error((msg or "not equal") .. ": got " .. vim.inspect(a) .. ", want " .. vim.inspect(b), 3)
  end
end

function H.tmp(name)
  local dir = vim.fn.getcwd() .. "/tests/tmp"
  vim.fn.mkdir(dir, "p")
  local path = dir .. "/" .. name
  vim.fn.delete(path, "rf")
  return path
end

function H.scratch(lines, ft)
  local buf = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  if ft then
    vim.bo[buf].filetype = ft
  end
  return buf
end

function H.floats()
  local n = 0
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(w).relative ~= "" then
      n = n + 1
    end
  end
  return n
end

return H
