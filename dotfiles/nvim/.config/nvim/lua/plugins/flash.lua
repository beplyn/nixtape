-- s: jump to any visible spot by its label; S: pick a treesitter node (a block, a call).
-- In visual mode S is nvim-surround's.
require("flash").setup({})

local map = vim.keymap.set
map({ "n", "x", "o" }, "s", function() require("flash").jump() end, { desc = "Flash" })
map({ "n", "o" }, "S", function() require("flash").treesitter() end, { desc = "Flash treesitter" })
map("o", "r", function() require("flash").remote() end, { desc = "Remote flash" })
