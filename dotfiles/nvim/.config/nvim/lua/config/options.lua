local host = require("host")

-- before any mapping is made
vim.g.mapleader = " "
vim.g.maplocalleader = " "

local opt = vim.opt

opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.splitbelow = true
opt.splitright = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.updatetime = 250
opt.timeoutlen = 400
opt.undofile = true
opt.ignorecase = true
opt.smartcase = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.expandtab = true

opt.termguicolors = true
opt.guifont = ("%s:h%d"):format(host.font.name, host.font.size)

-- command line and completion popups
opt.wildmenu = true
opt.wildmode = "longest:full,full"
opt.wildoptions = { "pum" }
opt.completeopt = { "menu", "menuone", "noselect" }
opt.pumheight = 8
opt.pumblend = 0

-- nvim 0.11+ hides virtual text by default; show messages inline
-- auto-session keeps each buffer's local options too
vim.opt.sessionoptions:append("localoptions")

-- short text at line ends; the cursor's line gets every message in full, below it
vim.diagnostic.config({
  virtual_text = { current_line = false },
  virtual_lines = { current_line = true },
  severity_sort = true,
})

-- no plugins in these languages
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
