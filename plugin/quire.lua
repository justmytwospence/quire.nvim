if vim.g.loaded_quire then
  return
end
vim.g.loaded_quire = 1

vim.api.nvim_create_user_command("Quire", function(opts)
  require("quire.command").run(opts)
end, {
  nargs = "*",
  range = true,
  complete = function(arglead, cmdline, pos)
    return require("quire.command").complete(arglead, cmdline, pos)
  end,
  desc = "Quire: long-form prose writing",
})
