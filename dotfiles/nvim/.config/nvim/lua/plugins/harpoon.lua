-- a short list of files to jump between
local harpoon = require("harpoon")
harpoon:setup({})

local map = vim.keymap.set
map("n", "<leader>ha", function() harpoon:list():add() end, { desc = "Add file" })
map("n", "<leader>hh", function() harpoon.ui:toggle_quick_menu(harpoon:list()) end, { desc = "File list" })
for i = 1, 4 do
  map("n", "<leader>" .. i, function() harpoon:list():select(i) end, { desc = "File " .. i })
end
