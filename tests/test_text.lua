local text = require("quire.text")

local T = {}

local function eq(a, b, msg)
  if not vim.deep_equal(a, b) then
    error((msg or "not equal") .. ": got " .. vim.inspect(a) .. ", want " .. vim.inspect(b), 2)
  end
end

local function count(lines, first, last)
  return #text.sentences(lines, first or 1, last or #lines)
end

function T.blocks_skip_front_matter_code_tables()
  local lines = {
    "---", "title: x", "---",
    "# Heading",
    "Para one",
    "continues.",
    "",
    "```", "code", "```",
    "| a | b |",
    "- item one",
    "  more of it",
    "- item two",
    "> quoted",
    "> more",
    "<!-- note -->",
    "Last.",
  }
  local b = text.blocks(lines)
  local kinds = {}
  for _, x in ipairs(b) do
    kinds[#kinds + 1] = x.kind .. ":" .. x.first .. "-" .. x.last
  end
  eq(kinds, { "heading:4-4", "paragraph:5-6", "list:12-13", "list:14-14", "quote:15-16", "paragraph:18-18" })
end

function T.sentences_abbreviations()
  eq(count({ "Dr. Smith arrived. He left." }), 2)
  eq(count({ "J. R. R. Tolkien wrote. Then he slept." }), 2)
  eq(count({ "See e.g. this one. Next." }), 2)
end

function T.sentences_quotes_and_ellipsis()
  eq(count({ "She said “stop.” Then ran." }), 2)
  eq(count({ "Wait… what?" }), 2)
  eq(count({ "No! Really? Yes." }), 3)
end

function T.sentences_map_back_across_lines()
  local lines = { "- First sentence goes", "  across lines. Second", "  one here." }
  local ss = text.sentences(lines, 1, 3)
  eq(#ss, 2)
  local function sub(s)
    if s.srow == s.erow then
      return lines[s.srow]:sub(s.scol + 1, s.ecol)
    end
    local parts = { lines[s.srow]:sub(s.scol + 1) }
    for r = s.srow + 1, s.erow - 1 do
      parts[#parts + 1] = lines[r]
    end
    parts[#parts + 1] = lines[s.erow]:sub(1, s.ecol)
    return table.concat(parts, "\n")
  end
  eq(sub(ss[1]), "First sentence goes\n  across lines.")
  eq(sub(ss[2]), "Second\n  one here.")
  eq(ss[1].srow, 1)
  eq(ss[1].scol, 2)
end

function T.count_words()
  eq(text.count_words({ "don’t stop—now", "```", "code here", "```" }), 3)
  eq(text.count_words({ "# A title", "", "- item", "1. numbered one" }), 5)
end

function T.syllables()
  local want = { cat = 1, table = 2, make = 1, beautiful = 3, readability = 5, the = 1, makes = 1 }
  for w, n in pairs(want) do
    eq(text.syllables(w), n, w)
  end
end

function T.words_offsets()
  local w = text.words("Hello, “world”—it's fine.")
  local got = {}
  for _, x in ipairs(w) do
    got[#got + 1] = x.word
  end
  eq(got, { "Hello", "world", "it's", "fine" })
  eq(w[1].s, 0)
  eq(w[1].e, 5)
end

function T.footnote_blocks()
  local b = text.blocks({ "Body text.", "", "[^1]: Note.", "    more of it", "", "Next." })
  local kinds = {}
  for _, x in ipairs(b) do
    kinds[#kinds + 1] = x.kind .. ":" .. x.first .. "-" .. x.last
  end
  eq(kinds, { "paragraph:1-1", "footnote:3-4", "paragraph:6-6" })
  eq(text.count_words({ "[^1]: Two words." }), 2)
end

function T.bucket()
  eq(text.bucket(4, { 4, 9, 17, 25 }), 1)
  eq(text.bucket(10, { 4, 9, 17, 25 }), 3)
  eq(text.bucket(26, { 4, 9, 17, 25 }), 5)
end

function T.strip_markdown()
  eq(text.strip_markdown("**Bold** [link](http://x) `code`[^1]"), "Bold link code")
end

return T
