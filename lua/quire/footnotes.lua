-- Footnote references and definitions (pure).
local text = require("quire.text")

local M = {}

--- { defs = { [id] = text }, refs = { {row, col, id, label} } }; rows 1-based, cols 0-based bytes.
function M.parse(lines)
  local defs, refs = {}, {}
  local inline = 0
  for _, b in ipairs(text.blocks(lines)) do
    if b.kind == "footnote" then
      local id, rest = lines[b.first]:match("^%[%^([^%]]+)%]:%s*(.*)$")
      if id then
        local parts = { rest }
        for row = b.first + 1, b.last do
          parts[#parts + 1] = (lines[row]:gsub("^%s+", ""))
        end
        defs[id] = text.strip_markdown(table.concat(parts, " "))
      end
    else
      for row = b.first, b.last do
        local line = lines[row]
        local found = {}
        local init = 1
        while true do
          local a, e, id = line:find("%[%^([^%]%s]+)%]", init)
          if not a then
            break
          end
          found[#found + 1] = { col = a - 1, id = id, label = id }
          init = e + 1
        end
        init = 1
        while true do
          local a, e, cap = line:find("%^(%b[])", init)
          if not a then
            break
          end
          found[#found + 1] = { col = a - 1, inline = cap:sub(2, -2) }
          init = e + 1
        end
        table.sort(found, function(x, y)
          return x.col < y.col
        end)
        for _, f in ipairs(found) do
          if f.inline then
            inline = inline + 1
            local id = "inline" .. inline
            defs[id] = text.strip_markdown(f.inline)
            refs[#refs + 1] = { row = row, col = f.col, id = id, label = tostring(inline) }
          else
            refs[#refs + 1] = { row = row, col = f.col, id = f.id, label = f.label }
          end
        end
      end
    end
  end
  return { defs = defs, refs = refs }
end

return M
