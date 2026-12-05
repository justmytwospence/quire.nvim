local H = dofile(vim.fn.getcwd() .. "/tests/helper.lua")
local quire = require("quire")
local highlights = require("quire.highlights")

local T = {}

function T.dim_is_readable_grey()
  quire.setup({ harper = { enabled = false } })
  H.eq(vim.api.nvim_get_hl(0, { name = "QuireDim" }).ctermfg, 244)
end

function T.blend_mixes_channels()
  H.eq(highlights.blend(0xffffff, 0x000000, 0.5), "#808080")
  H.eq(highlights.blend(nil, 0, 0.5), nil)
end

return T
