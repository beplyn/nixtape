-- completion: LSP (lsp-ai included), paths, buffer words; on the command line, commands
-- and arguments as you type
local cmp = require("blink.cmp")

cmp.setup({
  keymap = {
    preset = "none",
    -- <Tab> only highlights; <CR> confirms that pick, else newline
    ["<Tab>"] = { "select_next", "fallback" },
    ["<S-Tab>"] = { "select_prev", "fallback" },
    ["<Down>"] = { "select_next", "fallback" },
    ["<Up>"] = { "select_prev", "fallback" },
    ["<CR>"] = {
      function(c)
        if c.get_selected_item() then
          return c.accept()
        end
      end,
      "fallback",
    },
    ["<C-y>"] = { "select_and_accept" },
  },
  completion = {
    list = { selection = { preselect = false, auto_insert = false } },
    documentation = { auto_show = true, auto_show_delay_ms = 300 },
  },
  -- signature help while typing arguments
  signature = { enabled = true },
  sources = { default = { "lsp", "path", "buffer" } },
  cmdline = { enabled = true, completion = { menu = { auto_show = true } } },
  -- Rust matcher if its download works, else Lua
  fuzzy = { implementation = "prefer_rust" },
})
