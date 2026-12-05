local M = {}

local function helper()
  local src = vim.api.nvim_get_runtime_file("helper/define.swift", false)[1]
  if not src or vim.fn.executable("swiftc") == 0 then
    return nil
  end
  local bin = vim.fn.stdpath("cache") .. "/quire/define"
  local bs, ss = vim.uv.fs_stat(bin), vim.uv.fs_stat(src)
  if bs and ss and bs.mtime.sec >= ss.mtime.sec then
    return bin
  end
  vim.fn.mkdir(vim.fn.fnamemodify(bin, ":h"), "p")
  vim.notify("Quire: compiling the dictionary helper (once)…")
  local res = vim.system({ "swiftc", "-O", src, "-o", bin }, { text = true }):wait()
  if res.code ~= 0 then
    return nil
  end
  return bin
end

--- Lay a macOS dictionary entry out as readable lines (pure).
function M.format(raw)
  local s = raw:gsub("%s+$", "")
  for _, header in ipairs({ "PHRASAL VERBS", "PHRASES", "DERIVATIVES", "ORIGIN" }) do
    s = s:gsub(" " .. header .. " ", "\n\n" .. header .. "\n")
  end
  s = s:gsub(" • ", "\n  • ")
  s = s:gsub(" (%d%d?) (%l)", "\n%1 %2")
  return vim.split(s, "\n", { plain = true })
end

function M.define(word)
  word = (word or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if word == "" then
    return
  end
  local out
  local bin = helper()
  if bin then
    local res = vim.system({ bin, word }, { text = true }):wait()
    if res.code ~= 0 then
      vim.notify("Quire: no definition for '" .. word .. "'")
      return
    end
    out = res.stdout
  elseif vim.fn.executable("wn") == 1 then
    local res = vim.system({ "wn", word, "-over" }, { text = true }):wait()
    if res.code ~= 0 or (res.stdout or "") == "" then
      vim.notify("Quire: no definition for '" .. word .. "'")
      return
    end
    out = res.stdout
  else
    vim.notify("Quire: no dictionary available", vim.log.levels.ERROR)
    return
  end
  vim.lsp.util.open_floating_preview(M.format(out), "markdown", {
    border = "rounded", max_width = 80, focus_id = "quire_define",
  })
end

--- Words from a Datamuse reply (pure).
function M.parse_synonyms(json)
  local ok, data = pcall(vim.json.decode, json)
  local out = {}
  if ok and type(data) == "table" then
    for _, item in ipairs(data) do
      if type(item) == "table" and type(item.word) == "string" then
        out[#out + 1] = item.word
      end
    end
  end
  return out
end

--- Replace the word at cursor ({row, col}, 1-based row) with choice, keeping its case.
function M.replace_word(buf, cursor, choice)
  local row, col = cursor[1], cursor[2]
  local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
  local s, e = col + 1, col + 1
  local function word_byte(i)
    local c = line:sub(i, i)
    return c ~= "" and (c:match("[%w'\128-\255-]") ~= nil)
  end
  if not word_byte(s) then
    return false
  end
  while s > 1 and word_byte(s - 1) do
    s = s - 1
  end
  while word_byte(e + 1) do
    e = e + 1
  end
  local original = line:sub(s, e)
  if #original > 1 and original == original:upper() and original:match("%a") then
    choice = choice:upper()
  elseif original:sub(1, 1):match("%u") then
    choice = choice:sub(1, 1):upper() .. choice:sub(2)
  end
  vim.api.nvim_buf_set_text(buf, row - 1, s - 1, row - 1, e, { choice })
  return true
end

function M.synonyms(word)
  word = (word or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if word == "" then
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local url = "https://api.datamuse.com/words?ml=" .. vim.uri_encode(word) .. "&max=40"
  vim.system({ "curl", "-sS", "-f", "-m", "5", url }, { text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        vim.notify("Quire: synonym lookup failed", vim.log.levels.ERROR)
        return
      end
      local list = M.parse_synonyms(res.stdout)
      if #list == 0 then
        vim.notify("Quire: no synonyms for '" .. word .. "'")
        return
      end
      vim.ui.select(list, { prompt = "Synonyms for " .. word }, function(choice)
        if choice and vim.api.nvim_buf_is_valid(buf) then
          M.replace_word(buf, cursor, choice)
        end
      end)
    end)
  end)
end

return M
