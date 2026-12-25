local map = vim.keymap.set

-- finding things
map("n", "<leader>ff", function() Snacks.picker.files() end, { desc = "Find files" })
map("n", "<leader>fg", function() Snacks.picker.grep() end, { desc = "Live grep" })
map("n", "<leader>fb", function() Snacks.picker.buffers() end, { desc = "Find buffers" })
map("n", "<leader>e", function() Snacks.explorer() end, { desc = "File explorer" })
map("n", "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Diagnostics" })
map("n", "<leader>fr", function() Snacks.picker.recent() end, { desc = "Recent files" })
map("n", "<leader>fh", function() Snacks.picker.help() end, { desc = "Help" })
map("n", "<leader>fp", function() Snacks.picker.projects() end, { desc = "Projects" })

-- LSP: pickers on top of Neovim's grn, gra, grr, gri and K
map("n", "gd", function() Snacks.picker.lsp_definitions() end, { desc = "Go to definition" })
map("n", "<leader>ss", function() Snacks.picker.lsp_symbols() end, { desc = "Symbols in this file" })
map("n", "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, { desc = "Symbols in the workspace" })
map("n", "<leader>rn", function() return ":IncRename " .. vim.fn.expand("<cword>") end, { expr = true, desc = "Rename, previewed" })
map("n", "]]", function() Snacks.words.jump(1) end, { desc = "Next reference" })
map("n", "[[", function() Snacks.words.jump(-1) end, { desc = "Previous reference" })

-- git (in-file changes: lua/plugins/gitsigns.lua)
map("n", "<leader>gg", function() Snacks.lazygit() end, { desc = "Lazygit" })

-- buffers
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Delete buffer" })
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save buffer" })
map("n", "<leader>tc", "<cmd>TSContext toggle<cr>", { desc = "Toggle Treesitter Context" })

-- Esc also clears the search highlight
map("n", "<Esc>", "<cmd>nohlsearch<cr><Esc>", { desc = "Clear search highlight" })

-- j / k move by screen line over wrapped text; with a count (5j) by real lines
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

-- <A-j> / <A-k>: move the line (or selection) down / up, reindented
map("n", "<A-j>", "<cmd>execute 'move .+' . v:count1<cr>==", { desc = "Move line down" })
map("n", "<A-k>", "<cmd>execute 'move .-' . (v:count1 + 1)<cr>==", { desc = "Move line up" })
map("i", "<A-j>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move line down" })
map("i", "<A-k>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move line up" })
map("x", "<A-j>", ":<C-u>execute \"'<,'>move '>+\" . v:count1<cr>gv=gv", { silent = true, desc = "Move selection down" })
map("x", "<A-k>", ":<C-u>execute \"'<,'>move '<-\" . (v:count1 + 1)<cr>gv=gv", { silent = true, desc = "Move selection up" })

-- pasting over a selection keeps what you yanked, not what it replaced
map("x", "p", "P", { desc = "Paste, keep the register" })

map("v", ">", ">gv", { silent = true, desc = "Indent right and preserve visual selection" })
map("v", "<", "<gv", { silent = true, desc = "Indent left and preserve visual selection" })

-- debugging
map("n", "<leader>db", "<cmd>DapToggleBreakpoint<cr>", { desc = "Toggle breakpoint" })
map("n", "<leader>dc", "<cmd>DapContinue<cr>", { desc = "Continue debugger" })
map("n", "<leader>do", "<cmd>DapStepOver<cr>", { desc = "Step over" })
map("n", "<leader>di", "<cmd>DapStepInto<cr>", { desc = "Step into" })
map("n", "<leader>dO", "<cmd>DapStepOut<cr>", { desc = "Step out" })
map("n", "<leader>dt", "<cmd>DapTerminate<cr>", { desc = "Stop debugging" })
map("n", "<leader>du", function()
  require("lz.n").trigger_load("nvim-dap-ui")
  require("dapui").toggle()
end, { desc = "Debug panels" })
map("n", "<leader>oo", "<cmd>OverseerToggle<cr>", { desc = "Task list" })
map("n", "<leader>or", "<cmd>OverseerRun<cr>", { desc = "Run a task (CMake presets, make, cargo, …)" })

-- tests
map("n", "<leader>tt", "<cmd>Neotest summary toggle<cr>", { desc = "Test summary" })
map("n", "<leader>tr", "<cmd>Neotest run<cr>", { desc = "Run nearest test" })
map("n", "<leader>td", "<cmd>Neotest run focused<cr>", { desc = "Run focused test file" })
