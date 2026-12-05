local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local dictionary = require("quire.dictionary")

local T = {}

function T.format_breaks_out_sections()
  local f = assert(io.open(vim.fn.getcwd() .. "/tests/fixtures/lucid.txt", "rb"))
  local raw = f:read("*a")
  f:close()
  local lines = dictionary.format(raw)
  local origin
  for i, l in ipairs(lines) do
    if l == "ORIGIN" then
      origin = i
    end
  end
  H.eq(origin ~= nil, true, "has ORIGIN line")
  H.eq(lines[origin - 1], "", "blank line before ORIGIN")
  local bullet = false
  for _, l in ipairs(lines) do
    if l:match("^  • ") then
      bullet = true
    end
  end
  H.eq(bullet, true, "bullets on their own lines")
end

function T.parse_synonyms()
  H.eq(dictionary.parse_synonyms('[{"word":"clear"},{"word":"plain"},{"x":1}]'), { "clear", "plain" })
  H.eq(dictionary.parse_synonyms("garbage"), {})
end

function T.replace_word_keeps_case()
  local buf = H.scratch({ "Lucid prose and LUCID PROSE and lucid" })
  dictionary.replace_word(buf, { 1, 2 }, "clear")
  H.eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false)[1], "Clear prose and LUCID PROSE and lucid")
  dictionary.replace_word(buf, { 1, 19 }, "clear")
  H.eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false)[1], "Clear prose and CLEAR PROSE and lucid")
  dictionary.replace_word(buf, { 1, 35 }, "clear")
  H.eq(vim.api.nvim_buf_get_lines(buf, 0, -1, false)[1], "Clear prose and CLEAR PROSE and clear")
end

return T
