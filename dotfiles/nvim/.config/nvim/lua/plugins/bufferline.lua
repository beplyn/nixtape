local p = require("host")
local none = { fg = "NONE", bg = "NONE" }

require("bufferline").setup({
  options = {
    -- terminals have <C-/>, not a tab
    custom_filter = function(buf)
      return vim.bo[buf].buftype ~= "terminal"
    end,
    mode = "buffers",
    -- own the highlights; mini.base16 otherwise overrides them
    themable = false,
    diagnostics = "nvim_lsp",
    indicator = { style = "none" },
    separator_style = "thin",
    show_buffer_close_icons = false,
    show_close_icon = false,
  },
  highlights = {
    fill = { bg = "NONE" },
    background = { bg = "NONE" },
    tab = { bg = "NONE" },
    tab_selected = { bg = "NONE", fg = p.accent },
    separator_selected = none,
    separator = none,
    buffer_selected = { bg = "NONE", fg = p.accent, bold = true },
    buffer_visible = { bg = "NONE" },
    indicator_selected = none,
    indicator_visible = none,
    modified_selected = { bg = "NONE" },
  },
})
