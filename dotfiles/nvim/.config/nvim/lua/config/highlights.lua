-- The theme over mini.base16: see-through background, palette colours, no plugin fills.
-- On VimEnter (after the plugins) and every :colorscheme.
local p = require("host")
local hl = vim.api.nvim_set_hl

local groups =
{
  -- Stylix's see-through background
  NonText = { bg = "none", ctermbg = "none" },

  -- the start screen (snacks.dashboard)
  SnacksDashboardHeader = { fg = p.cyan },
  SnacksDashboardKey = { fg = p.accent },
  SnacksDashboardIcon = { fg = p.accent },
  SnacksDashboardDesc = { fg = p.subtext },
  SnacksDashboardTitle = { fg = p.blue },
  SnacksDashboardFooter = { fg = p.muted },

  -- punctuation
  ["@punctuation.delimiter"] = { fg = p.subtext },
  ["@punctuation.bracket"] = { fg = p.cyan },
  ["@punctuation.special"] = { fg = p.purple },

  -- identifiers
  ["@variable"] = { fg = p.foreground },
  ["@variable.builtin"] = { fg = p.purple, bold = true },
  ["@variable.parameter"] = { fg = p.red },
  ["@variable.member"] = { fg = p.blue },
  ["@property"] = { fg = p.yellow },
  ["@field"] = { fg = p.yellow },

  -- keywords
  ["@keyword"] = { fg = p.purple, bold = true },
  ["@operator"] = { fg = p.purple },
  ["@type"] = { fg = p.yellow },
  ["@function"] = { fg = p.blue },
  ["@function.builtin"] = { fg = p.blue, bold = true },

  -- literals
  ["@string"] = { fg = p.green },
  ["@string.special"] = { fg = p.cyan },
  ["@string.special.path"] = { fg = p.cyan },
  ["@string.special.uri"] = { fg = p.cyan },
  ["@escape"] = { fg = p.red },
  ["@boolean"] = { fg = p.orange, bold = true },
  ["@number"] = { fg = p.orange },
  ["@constant"] = { fg = p.orange },
  ["@embedded"] = { fg = p.yellow },

  -- transparency
  Normal = { bg = "NONE", ctermbg = "NONE" },
  NormalNC = { bg = "NONE", ctermbg = "NONE" },
  FoldColumn = { bg = "NONE" },
  EndOfBuffer = { bg = "NONE" },
  WinSeparator = { bg = "NONE", fg = p.surface },

  -- treesitter context
  TreesitterContext = { bg = "NONE" },
  TreesitterContextLineNumber = { bg = "NONE", fg = p.subtext },
  TreesitterContextBottom = { bg = "NONE", underline = false },

  -- transparent gutter, keep diff colours
  GitSignsAddNr = { bg = "NONE", fg = p.green },
  GitSignsChangeNr = { bg = "NONE", fg = p.blue },
  GitSignsDeleteNr = { bg = "NONE", fg = p.red },
  SignColumn = { bg = "NONE" },
  CursorLineNr = { bg = "NONE", fg = p.accent, bold = true },
  CursorLineSign = { bg = "NONE" },
  CursorLineFold = { bg = "NONE" },
  TabLine = { bg = "NONE" },
  TabLineFill = { bg = "NONE" },
  TabLineSel = { bg = "NONE", fg = p.accent },

  BufferLineDevIconNix = { bg = "NONE" },
  BufferLineDevIconNixSelected = { bg = "NONE" },
  BufferLineDevIconDefault = { bg = "NONE" },
  BufferLineDevIconDefaultSelected = { bg = "NONE" },
  DevIconNix = { bg = "NONE", fg = p.blue },

  -- comments
  Comment = { fg = p.cyan, italic = true },
  ["@comment"] = { fg = p.cyan, italic = true },
  ["@comment.documentation"] = { fg = p.cyan, italic = true },
  gitcommitComment = { fg = p.cyan, italic = true },
  SpecialComment = { fg = p.blue, italic = true },

  -- line numbers
  LineNr = { fg = p.subtext },
  LineNrAbove = { fg = p.subtext },
  LineNrBelow = { fg = p.subtext },

  -- no cursorline fill: terminal opacity shows through
  CursorLine = {},

  -- popup menus
  Pmenu = { bg = p.mantle, fg = p.foreground },
  PmenuSel = { bg = p.accent, fg = p.background, bold = true },
  PmenuSbar = { bg = p.mantle },
  PmenuThumb = { bg = p.accent },
  WildMenu = { bg = p.accent, fg = p.background, bold = true },

  -- floats: transparent, like the main window
  NormalFloat = { bg = "NONE", fg = p.foreground },
  FloatBorder = { bg = "NONE", fg = p.blue },
}

-- base16 gives these a surface bg that shows as grey blocks on the
-- transparent background; keep only the fg
local surface =
{
  "^GitSigns",           -- gutter signs
  "^DiagnosticFloating", -- DiagnosticSign* link here
  "^SnacksIndent",       -- indent guides
  "^Todo$",              -- TODO in comments
  "^Folded$",
  "^WhichKey",
}

local function apply()
  for name, attrs in pairs(vim.api.nvim_get_hl(0, {})) do
    if attrs.bg and not attrs.link then
      for _, pattern in ipairs(surface) do
        if name:match(pattern) then
          attrs.bg = nil
          hl(0, name, attrs)
          break
        end
      end
    end
  end
  for name, attrs in pairs(groups) do
    hl(0, name, attrs)
  end
end

vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, {
  desc = "Theme highlights over mini.base16",
  callback = apply,
})
