-- completion: LSP (lsp-ai included), paths, buffer words; on the command line, commands
-- and arguments as you type
local cmp = require("blink.cmp")

cmp.setup({
  keymap = {
    preset = "none",
    -- <Tab> highlights (or jumps to the next snippet placeholder); <CR> confirms that pick, else newline
    ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
    ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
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
    ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
    ["<C-e>"] = { "cancel", "fallback" },
    ["<C-b>"] = { "scroll_documentation_up", "fallback" },
    ["<C-f>"] = { "scroll_documentation_down", "fallback" },
  },
  completion = {
    list = { selection = { preselect = false, auto_insert = false } },
    documentation = { auto_show = true, auto_show_delay_ms = 300 },
  },
  -- signature help while typing arguments
  signature = { enabled = true },
  sources = { default = { "lsp", "path", "buffer" } },
  cmdline = {
    enabled = true,
    -- <Tab> takes the first item, then the next; <CR> runs what's picked; <Left>/<Right>/<End>
    -- move the cursor and <Up>/<Down> walk the history, as usual
    keymap = {
      preset = "cmdline",
      ["<CR>"] = { "accept_and_enter", "fallback" },
      ["<Left>"] = false,
      ["<Right>"] = false,
      ["<End>"] = false,
    },
    completion = {
      list = { selection = { preselect = false, auto_insert = true } },
      -- the menu on its own for `:` only; searches stay quiet (<Tab> still shows it)
      menu = { auto_show = function() return vim.fn.getcmdtype() == ":" end },
    },
  },
  -- Rust matcher if its download works, else Lua
  fuzzy = { implementation = "prefer_rust" },
})
