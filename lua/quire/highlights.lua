local M = {}

local groups = {
  QuireDim = { ctermfg = 8, fg = "#6c6c6c" },
  QuireBackdrop = { link = "Normal" },
  QuireHard = { ctermbg = 3, ctermfg = 0, bg = "#3d3a1e" },
  QuireVeryHard = { ctermbg = 1, ctermfg = 0, bg = "#4a2222" },
  QuireAdverb = { ctermfg = 4, underline = true, fg = "#5f87d7" },
  QuirePassive = { ctermfg = 2, underline = true, fg = "#5faf5f" },
  QuireQualifier = { ctermfg = 5, underline = true, fg = "#af5faf" },
  QuireRepeat = { ctermfg = 6, underdotted = true, fg = "#5fafaf" },
  QuireGrade = { link = "Comment" },
  QuireDiffAdd = { ctermfg = 2, underline = true, fg = "#87af5f" },
  QuireDiffDelete = { ctermfg = 1, strikethrough = true, fg = "#d75f5f" },
  QuireSpeaking = { link = "Visual" },
}

function M.define()
  for name, spec in pairs(groups) do
    vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", spec, { default = true }))
  end
end

return M
