local config = require("quire.config")

local M = {}

local function blend(a, b, t)
  if not a or not b then
    return nil
  end
  local function ch(v, shift)
    return math.floor(v / 2 ^ shift) % 256
  end
  local out = 0
  for _, shift in ipairs({ 16, 8, 0 }) do
    local c = math.floor(ch(a, shift) * (1 - t) + ch(b, shift) * t + 0.5)
    out = out * 256 + c
  end
  return string.format("#%06x", out)
end
M.blend = blend

local fixed = {
  QuireBackdrop = { link = "Normal" },
  QuireLen1 = { ctermfg = 5, fg = "#b294bb" },
  QuireLen2 = { ctermfg = 6, fg = "#8abeb7" },
  QuireLen3 = { ctermfg = 2, fg = "#b5bd68" },
  QuireLen4 = { ctermfg = 3, fg = "#f0c674" },
  QuireLen5 = { ctermfg = 1, fg = "#cc6666" },
  QuireHard = { ctermbg = 3, ctermfg = 0, bg = "#3d3a1e" },
  QuireVeryHard = { ctermbg = 1, ctermfg = 0, bg = "#4a2222" },
  QuireAdverb = { ctermfg = 4, underline = true, fg = "#5f87d7" },
  QuirePassive = { ctermfg = 2, underline = true, fg = "#5faf5f" },
  QuireRepeat = { ctermfg = 6, underdotted = true, fg = "#5fafaf" },
  QuireHedge = { ctermfg = 6, underline = true, fg = "#8abeb7" },
  QuireFiller = { ctermfg = 6, underdotted = true, fg = "#8abeb7" },
  QuireComplex = { ctermfg = 5, underline = true, fg = "#b294bb" },
  QuireWordy = { ctermfg = 5, underdashed = true, fg = "#b294bb" },
  QuireCliche = { ctermfg = 1, underdashed = true, fg = "#cc6666" },
  QuireRedundant = { ctermfg = 1, underline = true, fg = "#cc6666" },
  QuireExpletive = { ctermfg = 3, underline = true, fg = "#f0c674" },
  QuireOpener = { ctermfg = 3, underdotted = true, fg = "#f0c674" },
  QuireSticky = { underdotted = true },
  QuireMonotone = { ctermfg = 3, underdouble = true, fg = "#f0c674" },
  QuireTypo = { ctermbg = 8, bg = "#373b41" },
  QuireFilter = { ctermfg = 5, underdotted = true, fg = "#b294bb" },
  QuireCount = { link = "QuireMargin" },
  QuireCountCurrent = { ctermfg = 15, bold = true, fg = "#ffffff" },
  QuireCountLong = { ctermfg = 3, fg = "#f0c674" },
  QuireCountVeryLong = { ctermfg = 1, fg = "#cc6666" },
  QuireGrade = { link = "QuireMargin" },
  QuireGradeHard = { ctermfg = 3, fg = "#f0c674" },
  QuireGradeVeryHard = { ctermfg = 1, fg = "#cc6666" },
  QuireSection = { ctermfg = 7, bold = true, fg = "#a7aaa7" },
  QuireFootnoteLabel = { ctermfg = 4, bold = true, fg = "#81a2be" },
  QuireFootnote = { link = "QuireMargin" },
  QuireNoteKind = { ctermfg = 5, bold = true, fg = "#b294bb" },
  QuireNote = { link = "QuireMargin" },
  QuireExplainLabel = { ctermfg = 6, bold = true, fg = "#8abeb7" },
  QuireExplain = { ctermfg = 7, italic = true, fg = "#a7aaa7" },
  QuireDiffAdd = { ctermfg = 2, underline = true, fg = "#87af5f" },
  QuireDiffDelete = { ctermfg = 1, strikethrough = true, fg = "#d75f5f" },
  QuireSpeaking = { link = "Visual" },
}

function M.define()
  local cfg = config.get()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  local groups = vim.tbl_extend("force", {}, fixed, {
    QuireDim = { ctermfg = cfg.focus.dim_cterm, fg = blend(normal.fg, normal.bg, cfg.focus.dim_blend) or "#808080" },
    QuireMargin = { ctermfg = 7, fg = blend(normal.fg, normal.bg, 0.3) or "#a7aaa7" },
  })
  for name, spec in pairs(groups) do
    vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", spec, { default = true }))
  end
end

return M
