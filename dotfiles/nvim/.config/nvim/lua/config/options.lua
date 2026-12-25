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
-- the system clipboard for y / p (wl-clipboard); after start-up, its check costs ~10ms
vim.schedule(function() opt.clipboard = "unnamedplus" end)
-- :q with unsaved changes asks instead of failing
opt.confirm = true
-- :s/…/…/ previews every match, the off-screen ones in a split
opt.inccommand = "split"
-- wrapped lines scroll by screen line; splits keep the text where it was
opt.smoothscroll = true
opt.splitkeep = "screen"
-- block selections can go past line ends
opt.virtualedit = "block"

opt.termguicolors = true
opt.guifont = ("%s:h%d"):format(host.font.name, host.font.size)

opt.wildmenu = true
opt.wildmode = "longest:full,full"
opt.wildoptions = { "pum" }
opt.completeopt = { "menu", "menuone", "noselect" }
opt.pumheight = 8
opt.pumblend = 0

-- nvim 0.11+ hides virtual text; show messages inline
-- auto-session keeps buffer-local options too
vim.opt.sessionoptions:append("localoptions")

-- short text at line ends; the cursor line gets every message in full, below
vim.diagnostic.config({
  virtual_text = { current_line = false },
  virtual_lines = { current_line = true },
  severity_sort = true,
})

-- lspconfig, neotest, plenary… still call these two, deprecated in 0.11 and gone in 0.15;
-- plain copies keep them working without a checkhealth warning.
vim.tbl_flatten = function(t)
  local out = {}
  local function walk(list)
    for _, v in ipairs(list) do
      if type(v) == "table" then
        walk(v)
      else
        out[#out + 1] = v
      end
    end
  end
  walk(t)
  return out
end
vim.F.if_nil = function(...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if v ~= nil then
      return v
    end
  end
end

vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
