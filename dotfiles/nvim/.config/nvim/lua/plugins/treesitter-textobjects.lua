-- text objects from treesitter: af / if a function, ac / ic a class, aa / ia an argument,
-- ai / ii a conditional. ]f / [f jump to the next / previous function, ]F / [F to its end
-- (only functions: Neovim's own ]a, ]l and ]c stay).
require("nvim-treesitter-textobjects").setup({
  select = { lookahead = true },
  move = { set_jumps = true },
})

local select = require("nvim-treesitter-textobjects.select")
local move = require("nvim-treesitter-textobjects.move")
local map = vim.keymap.set

for key, o in pairs({
  f = { "@function", "function" },
  c = { "@class", "class" },
  a = { "@parameter", "argument" },
  i = { "@conditional", "conditional" },
}) do
  local query, name = o[1], o[2]
  map({ "x", "o" }, "a" .. key, function()
    select.select_textobject(query .. ".outer", "textobjects")
  end, { desc = "a " .. name })
  map({ "x", "o" }, "i" .. key, function()
    select.select_textobject(query .. ".inner", "textobjects")
  end, { desc = "inner " .. name })
end

local fn = "@function.outer"
map({ "n", "x", "o" }, "]f", function() move.goto_next_start(fn, "textobjects") end, { desc = "Next function" })
map({ "n", "x", "o" }, "[f", function() move.goto_previous_start(fn, "textobjects") end, { desc = "Previous function" })
map({ "n", "x", "o" }, "]F", function() move.goto_next_end(fn, "textobjects") end, { desc = "Next function end" })
map({ "n", "x", "o" }, "[F", function() move.goto_previous_end(fn, "textobjects") end, { desc = "Previous function end" })
