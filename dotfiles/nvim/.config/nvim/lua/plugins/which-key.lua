local wk = require("which-key")
wk.setup({})

-- the <leader> menus
wk.add({
  { "<leader>b", group = "buffer" },
  { "<leader>c", group = "code" },
  { "<leader>d", group = "debug" },
  { "<leader>f", group = "find" },
  { "<leader>g", group = "git" },
  { "<leader>h", group = "harpoon" },
  { "<leader>o", group = "tasks" },
  { "<leader>r", group = "rename" },
  { "<leader>s", group = "symbols" },
  { "<leader>t", group = "test" },
  { "<leader>x", group = "diagnostics" },
})
