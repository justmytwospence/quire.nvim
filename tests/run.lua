local root = vim.fn.getcwd()
vim.opt.rtp:prepend(root)
vim.cmd("runtime plugin/quire.lua")
vim.fn.mkdir(root .. "/tests/tmp", "p")

local files = vim.fn.sort(vim.fn.glob(root .. "/tests/test_*.lua", false, true))
local passed, failed = 0, 0
local print = function(...)
  io.stdout:write(table.concat(vim.tbl_map(tostring, { ... }), "\t") .. "\n")
  io.stdout:flush()
end
for _, file in ipairs(files) do
  local name = vim.fn.fnamemodify(file, ":t:r")
  local ok, tests = pcall(dofile, file)
  if not ok then
    failed = failed + 1
    print("FAIL " .. name .. ": load error: " .. tostring(tests))
  else
    local names = vim.tbl_keys(tests)
    table.sort(names)
    for _, test in ipairs(names) do
      local ok2, err = pcall(tests[test])
      if ok2 then
        passed = passed + 1
        print("ok " .. name .. ":" .. test)
      else
        failed = failed + 1
        print("FAIL " .. name .. ":" .. test .. ": " .. tostring(err))
      end
    end
  end
end
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed > 0 and 1 or 0)
