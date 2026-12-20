-- file, folder and kind icons. It stands in for nvim-web-devicons, which bufferline, lualine and
-- trouble ask for (that one calls the deprecated vim.F.if_nil; which-key wants this one)
require("mini.icons").setup({})
MiniIcons.mock_nvim_web_devicons()
