vim.g.mapleader = " "
vim.g.maplocalleader = ","
vim.opt.rtp:prepend(vim.fn.expand("~/Projects/quire.nvim"))
vim.cmd("filetype plugin indent on")
require("quire").setup({})
