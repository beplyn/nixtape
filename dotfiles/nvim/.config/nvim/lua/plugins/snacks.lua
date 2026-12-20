-- the start screen: shortcuts on the left; recent files, projects and the repo's
-- git status on the right
require("snacks").setup({
  -- files, grep, buffers (lua/config/keymaps.lua), and the tree in place of netrw
  -- frecency and history in SQLite (Nix's, from NVIM_SQLITE; else the system's)
  picker = { enabled = true, db = { sqlite3_path = vim.env.NVIM_SQLITE } },
  -- a file given on the command line shows before the plugins have loaded
  quickfile = { enabled = true },
  -- animated <C-d> / <C-u> / wheel scrolling
  scroll = { enabled = true },
  -- the gutter: marks and diagnostics left of the numbers, folds and git changes right
  statuscolumn = { enabled = true },
  -- the current indent scope (the indent guides use it); [i / ]i jump to its edges. No ii / ai:
  -- those are the treesitter conditional (lua/plugins/treesitter-textobjects.lua)
  scope = { enabled = true, keys = { textobject = {} } },
  explorer = { enabled = true },
  -- indent guides with the current scope, highlights of the word under the cursor ([[ ]])
  indent = { enabled = true },
  words = { enabled = true },
  -- vim.notify as pop-ups; huge files open without treesitter and LSP
  notifier = { enabled = true },
  bigfile = { enabled = true },
  -- vim.ui.input (LSP rename, the debugger's "Program:") in a small float
  input = { enabled = true },
  -- <leader>gg, in the theme's colours
  lazygit = {},
  -- <C-/> (lua/config/terminal.lua); Esc twice is that file's, for every terminal
  terminal = { win = { keys = { term_normal = false } } },
  dashboard = {
    enabled = true,
    preset = {
      header = [[
      _     _
 _ _ (_)_ _| |_ __ _ _ __  ___
| ' \| \ \ /  _/ _` | '_ \/ -_)
|_||_|_/_\_\\__\__,_| .__/\___|
                    |_|
]],
      keys = {
        { icon = " ", key = "n", desc = "New file", action = ":ene | startinsert" },
        { icon = "󰈞 ", key = "f", desc = "Find file", action = ":lua Snacks.picker.files()" },
        { icon = "󰄉 ", key = "r", desc = "Recent files", action = ":lua Snacks.picker.recent()" },
        { icon = "󰊄 ", key = "g", desc = "Live grep", action = ":lua Snacks.picker.grep()" },
        { icon = " ", key = "s", desc = "Restore session", action = ":AutoSession restore" },
        { icon = " ", key = "c", desc = "Config", action = ":cd /etc/nixos | e flake.nix" },
        { icon = "󰩈 ", key = "q", desc = "Quit", action = ":qa" },
      },
    },
    sections = {
      { section = "header" },
      { section = "keys", gap = 1, padding = 1 },
      -- snacks' own "startup" section reads lazy.nvim's stats; this is the same line without it
      function()
        local ms = (vim.uv.hrtime() - vim.g.start_time) / 1e6
        return {
          align = "center",
          text = { { "⚡ Neovim loaded in ", hl = "footer" }, { ("%.0fms"):format(ms), hl = "special" } },
        }
      end,
      { pane = 2, icon = " ", title = "Recent files", section = "recent_files", indent = 2, padding = 1 },
      { pane = 2, icon = " ", title = "Projects", section = "projects", indent = 2, padding = 1 },
      {
        pane = 2,
        icon = " ",
        title = "Git status",
        section = "terminal",
        enabled = function()
          return Snacks.git.get_root() ~= nil
        end,
        cmd = "git status --short --branch --renames",
        height = 5,
        padding = 1,
        ttl = 300,
        indent = 3,
      },
    },
  },
})
