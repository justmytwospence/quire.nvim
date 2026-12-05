local config = require("quire.config")
local text = require("quire.text")

local M = {}

local SUBS = {
  "help", "page", "checks", "check", "issues", "explain", "goal", "stats", "read", "define",
  "synonyms", "notes", "snapshot", "snapshots", "diff", "sentences", "unwrap",
}
local ARGS = {
  page = { "on", "off" },
  checks = { "on", "off" },
  read = { "paragraph", "section", "buffer", "stop" },
  notes = { "paragraph", "section", "buffer", "clear", "dismiss" },
  sentences = { "paragraph", "section", "buffer" },
  unwrap = { "paragraph", "section", "buffer" },
}

local function filter(list, lead)
  return vim.tbl_filter(function(x)
    return vim.startswith(x, lead)
  end, list)
end

function M.complete(arglead, cmdline)
  local parts = vim.split(cmdline, "%s+", { trimempty = true })
  local positions = #parts - 1 + (cmdline:match("%s$") and 1 or 0)
  if positions <= 1 then
    return filter(SUBS, arglead)
  end
  local sub = parts[2]
  if sub == "check" then
    if positions == 2 then
      return filter(vim.tbl_map(function(c)
        return c.name
      end, require("quire.checks").CHECKS), arglead)
    end
    return filter({ "on", "off" }, arglead)
  end
  if sub == "diff" then
    local names = { "off" }
    if vim.b.quire_attached then
      for _, e in ipairs(require("quire.snapshots").list(vim.api.nvim_get_current_buf())) do
        names[#names + 1] = e.name
      end
    end
    return filter(names, arglead)
  end
  return filter(ARGS[sub] or {}, arglead)
end

--- Rows an action applies to, from a range, or the scope argument (default paragraph).
local function scope(buf, arg, opts)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if opts.range and opts.range > 0 then
    return opts.line1, opts.line2, "the selection"
  end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  if arg == "buffer" then
    return 1, #lines, "the buffer"
  elseif arg == "section" then
    local a, b = text.section(lines, row)
    return a, b, "the section"
  end
  local block = text.block_at(text.blocks(lines), row)
  if block then
    return block.first, block.last, "the paragraph"
  end
  return row, row, "the line"
end

local function float(lines)
  vim.lsp.util.open_floating_preview(lines, "text", { border = "rounded", max_width = 80, focus_id = "quire_stats" })
end

local function stats()
  local goals = require("quire.goals")
  local goal = goals.goal()
  local streak, best = goals.streak()
  local lines = {
    string.format("Today  %d / %d words", goals.words_on(), goal),
    string.format("Streak %d days (best %d)", streak, best),
    "",
  }
  for _, d in ipairs(goals.recent(7)) do
    local bar = string.rep("#", math.min(20, math.floor(d.words / goal * 10)))
    lines[#lines + 1] = string.format("%s %5d  %s", d.label, d.words, bar)
  end
  lines[#lines + 1] = ""
  local buf = vim.api.nvim_get_current_buf()
  vim.list_extend(lines, require("quire.checks").summary(vim.api.nvim_buf_get_lines(buf, 0, -1, false)))
  float(lines)
end

local function snapshot_entry(buf, name)
  local list = require("quire.snapshots").list(buf)
  if name then
    for _, e in ipairs(list) do
      if e.name == name then
        return e
      end
    end
    return nil
  end
  for _, e in ipairs(list) do
    if e.kind == "named" then
      return e
    end
  end
  return list[1]
end

-- Everything Quire does, for :Quire with no arguments: { label, key name or literal, subcommand }.
local PALETTE = {
  { "Writing page on/off", "page", "page" },
  { "Prose checks on/off", "checks", "checks" },
  { "Choose which checks to show", nil, "check" },
  { "Explain the issue under the cursor", nil, "explain" },
  { "List every issue", nil, "issues" },
  { "Read this paragraph aloud", nil, "read" },
  { "Stop reading", nil, "read stop" },
  { "Define the word under the cursor", "define", "define" },
  { "Synonyms for the word under the cursor", nil, "synonyms" },
  { "AI notes on this paragraph", nil, "notes" },
  { "AI notes on this section", nil, "notes section" },
  { "Clear AI notes", nil, "notes clear" },
  { "Snapshot this draft", nil, "snapshot" },
  { "Show changes since the last snapshot", nil, "diff" },
  { "Word count, goal and streak", nil, "stats" },
  { "One sentence per line (this paragraph)", nil, "sentences" },
}

function M.palette()
  local keys = require("quire.keys")
  vim.ui.select(PALETTE, {
    prompt = "Quire",
    format_item = function(item)
      local key = item[2] and keys.display(item[2]) or ""
      return string.format("%-42s %s", item[1], key)
    end,
  }, function(item)
    if item then
      vim.cmd("Quire " .. item[3])
    end
  end)
end

function M.run(opts)
  local args = opts.fargs
  if #args == 0 and not (opts.range and opts.range > 0) then
    if vim.b.quire_attached then
      return M.palette()
    end
  end
  local sub = args[1] or "help"
  local buf = vim.api.nvim_get_current_buf()
  if not vim.b[buf].quire_attached then
    vim.notify("Quire: not a prose buffer (filetypes: " .. table.concat(config.get().filetypes, ", ") .. ")", vim.log.levels.WARN)
    return
  end
  local arg = args[2]

  if sub == "help" then
    M.palette()
  elseif sub == "page" or sub == "checks" then
    local modes = require("quire.modes")
    local current = sub == "page" and modes.page_on(buf) or modes.checks_on(buf)
    local want = not current
    if arg == "on" or arg == "off" then
      want = arg == "on"
    end
    if sub == "page" then
      modes.set_page(buf, want)
    else
      modes.set_checks(buf, want)
    end
  elseif sub == "check" then
    local annotate = require("quire.annotate")
    if not arg then
      annotate.panel()
    else
      local known = false
      for _, c in ipairs(require("quire.checks").CHECKS) do
        known = known or c.name == arg
      end
      if not known then
        vim.notify(string.format("Quire: unknown check '%s'", arg), vim.log.levels.ERROR)
        return
      end
      local state = args[3]
      if state == "on" or state == "off" then
        annotate.set(arg, state == "on")
      else
        annotate.toggle(arg)
      end
      vim.notify("Quire: " .. arg .. (annotate.enabled()[arg] and " on" or " off"))
    end
  elseif sub == "issues" then
    require("quire.annotate").issues(buf)
  elseif sub == "explain" then
    local cursor = vim.api.nvim_win_get_cursor(0)
    local msgs = require("quire.annotate").explanations(buf, cursor[1], cursor[2])
    if #msgs == 0 then
      vim.notify("Quire: nothing to explain here")
    else
      vim.lsp.util.open_floating_preview(msgs, "text", { border = "rounded", max_width = 80, focus_id = "quire_explain" })
    end
  elseif sub == "goal" then
    local goals = require("quire.goals")
    local n = tonumber(arg)
    if n then
      goals.set_goal(n)
      vim.notify("Quire: daily goal " .. n .. " words")
    else
      vim.notify("Quire: " .. goals.status())
    end
  elseif sub == "stats" then
    stats()
  elseif sub == "read" then
    if arg == "stop" then
      require("quire.speech").stop()
    else
      local l1, l2 = scope(buf, arg, opts)
      require("quire.speech").read(buf, l1, l2)
    end
  elseif sub == "define" then
    require("quire.dictionary").define(arg or vim.fn.expand("<cword>"))
  elseif sub == "synonyms" then
    require("quire.dictionary").synonyms(arg or vim.fn.expand("<cword>"))
  elseif sub == "notes" then
    local notes = require("quire.notes")
    if arg == "clear" then
      notes.clear(buf)
    elseif arg == "dismiss" then
      notes.dismiss(buf)
    else
      local l1, l2, label = scope(buf, arg, opts)
      notes.request(buf, l1, l2, label)
    end
  elseif sub == "snapshot" then
    local snapshots = require("quire.snapshots")
    if arg then
      snapshots.take(buf, table.concat(args, " ", 2), "named")
    else
      vim.ui.input({ prompt = "Snapshot name: ", default = os.date("%Y-%m-%d %H:%M") }, function(name)
        if name and name ~= "" then
          snapshots.take(buf, name, "named")
        end
      end)
    end
  elseif sub == "snapshots" then
    local snapshots = require("quire.snapshots")
    local list = snapshots.list(buf)
    if #list == 0 then
      vim.notify("Quire: no snapshots yet")
      return
    end
    vim.ui.select(list, {
      prompt = "Diff against snapshot",
      format_item = function(e)
        return string.format("%s  (%s, %d words)", e.name, e.kind, e.words or 0)
      end,
    }, function(choice)
      if choice then
        snapshots.diff(buf, choice)
      end
    end)
  elseif sub == "diff" then
    local snapshots = require("quire.snapshots")
    if arg == "off" or (not arg and snapshots.is_active(buf)) then
      snapshots.diff_off(buf)
    else
      local entry = snapshot_entry(buf, arg and table.concat(args, " ", 2) or nil)
      if not entry then
        vim.notify("Quire: no snapshot" .. (arg and (" named '" .. arg .. "'") or "s yet"), vim.log.levels.WARN)
        return
      end
      snapshots.diff(buf, entry)
    end
  elseif sub == "sentences" or sub == "unwrap" then
    local l1, l2 = scope(buf, arg, opts)
    require("quire.prose")[sub == "sentences" and "to_sentences" or "unwrap"](buf, l1, l2)
  else
    vim.notify("Quire: unknown subcommand '" .. sub .. "'", vim.log.levels.ERROR)
  end
end

return M
