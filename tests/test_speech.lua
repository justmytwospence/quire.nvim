local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local speech = require("quire.speech")

local T = {}

function T.clean_strips_markdown()
  H.eq(speech.clean("**Bold** [link](http://x) `code`[^1]"), "Bold link code")
  H.eq(speech.clean("## A heading"), "A heading")
  H.eq(speech.clean("snake_case and _em_ text"), "snake_case and em text")
end

local function with_stubs(fn)
  quire.setup({ harper = { enabled = false }, speech = { backend = "say" }, goals = { stats_path = H.tmp("speech-stats.json") }, snapshots = { dir = H.tmp("speech-snaps") } })
  local synth, play = speech._synth, speech._play
  local ok, err = pcall(fn)
  speech._synth, speech._play = synth, play
  speech.stop()
  if not ok then
    error(err, 0)
  end
end

function T.reads_sentences_in_order_and_highlights_current()
  with_stubs(function()
    local buf = H.scratch({ "One here. Two here. Three here." }, "markdown")
    local played = {}
    speech._synth = function(_, cb)
      cb("fake.wav")
    end
    speech._play = function(item, _, cb)
      local marks = vim.api.nvim_buf_get_extmarks(buf, speech.ns, 0, -1, {})
      played[#played + 1] = { item.text, marks[1] and marks[1][3] }
      cb()
    end
    speech.read(buf, 1, 1)
    H.eq(played, { { "One here.", 0 }, { "Two here.", 10 }, { "Three here.", 20 } })
    H.eq(#vim.api.nvim_buf_get_extmarks(buf, speech.ns, 0, -1, {}), 0, "highlight cleared at the end")
  end)
end

function T.stop_prevents_further_items()
  with_stubs(function()
    local buf = H.scratch({ "One here. Two here. Three here." }, "markdown")
    local played = 0
    speech._synth = function(_, cb)
      cb("fake.wav")
    end
    speech._play = function(_, _, cb)
      played = played + 1
      speech.stop()
      cb()
    end
    speech.read(buf, 1, 1)
    H.eq(played, 1)
  end)
end

return T
