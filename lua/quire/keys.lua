local M = {}

function M.apply(buf)
  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = "Quire: " .. desc })
  end
  local function cmd(args)
    return "<Cmd>Quire " .. args .. "<CR>"
  end
  local function range(args)
    return ":Quire " .. args .. "<CR>"
  end
  local l = "<LocalLeader>"
  map("n", l .. "d", cmd("draft"), "toggle draft mode")
  map("n", l .. "e", cmd("edit"), "toggle edit mode")
  map("n", l .. "z", cmd("zen"), "toggle zen layout")
  map("n", l .. "f", cmd("focus"), "toggle sentence focus")
  map("n", l .. "r", cmd("read paragraph"), "read the paragraph aloud")
  map("x", l .. "r", range("read"), "read the selection aloud")
  map("n", l .. "s", cmd("read stop"), "stop reading")
  map("n", "K", cmd("define"), "define the word")
  map("n", l .. "t", cmd("synonyms"), "synonyms for the word")
  map("n", l .. "n", cmd("notes paragraph"), "AI notes on the paragraph")
  map("x", l .. "n", range("notes"), "AI notes on the selection")
  map("n", l .. "N", cmd("notes section"), "AI notes on the section")
  map("n", l .. "x", cmd("notes dismiss"), "dismiss the note here")
  map("n", "]r", function()
    require("quire.notes").jump(1)
  end, "next note")
  map("n", "[r", function()
    require("quire.notes").jump(-1)
  end, "previous note")
  map("n", l .. "S", cmd("snapshot"), "take a snapshot")
  map("n", l .. "D", cmd("diff"), "toggle word diff against the latest snapshot")
  map("n", l .. "g", cmd("stats"), "writing stats")
  map("n", l .. "h", cmd("help"), "everything Quire does")
  map("n", l .. "c", cmd("check"), "check list")
  map("n", l .. "i", cmd("issues"), "list every issue")
  map("n", l .. "?", cmd("explain"), "explain the issue here")
  map("n", l .. "w", cmd("sentences"), "one sentence per line")
  map("x", l .. "w", range("sentences"), "one sentence per line")
end

return M
