local map = vim.keymap.set

-- finding things
map("n", "<leader>ff", function() Snacks.picker.files() end, { desc = "Find files" })
map("n", "<leader>fg", function() Snacks.picker.grep() end, { desc = "Live grep" })
map("n", "<leader>fb", function() Snacks.picker.buffers() end, { desc = "Find buffers" })
map("n", "<leader>e", function() Snacks.explorer() end, { desc = "File explorer" })
map("n", "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Diagnostics" })
map("n", "<leader>cs", "<cmd>AerialToggle<cr>", { desc = "Code symbols" })

-- buffers
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Delete buffer" })
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save buffer" })
map("n", "<leader>tc", "<cmd>TSContext toggle<cr>", { desc = "Toggle Treesitter Context" })

-- indent and keep the selection
map("v", ">", ">gv", { silent = true, desc = "Indent right and preserve visual selection" })
map("v", "<", "<gv", { silent = true, desc = "Indent left and preserve visual selection" })

-- debugging
map("n", "<leader>db", "<cmd>DapToggleBreakpoint<cr>", { desc = "Toggle breakpoint" })
map("n", "<leader>dc", "<cmd>DapContinue<cr>", { desc = "Continue debugger" })
map("n", "<leader>do", "<cmd>DapStepOver<cr>", { desc = "Step over" })
map("n", "<leader>di", "<cmd>DapStepInto<cr>", { desc = "Step into" })
map("n", "<leader>oo", "<cmd>OverseerToggle<cr>", { desc = "Task list" })

-- tests
map("n", "<leader>tt", "<cmd>Neotest summary toggle<cr>", { desc = "Test summary" })
map("n", "<leader>tr", "<cmd>Neotest run<cr>", { desc = "Run nearest test" })
map("n", "<leader>td", "<cmd>Neotest run focused<cr>", { desc = "Run focused test file" })
