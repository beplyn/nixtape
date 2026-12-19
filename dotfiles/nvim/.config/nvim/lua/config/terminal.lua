-- Neovim's terminal. Floating ones (lazygit) keep every key for the program in them.
local map = vim.keymap.set

local function floating()
  return vim.api.nvim_win_get_config(0).relative ~= ""
end

-- Esc twice quickly: normal mode. The first one still reaches the shell at once (vi mode, fzf)
local esc_timer = vim.uv.new_timer()
map("t", "<Esc>", function()
  if floating() then
    return "<Esc>"
  end
  if esc_timer:is_active() then
    esc_timer:stop()
    return "<C-\\><C-n>"
  end
  esc_timer:start(200, 0, function() end)
  return "<Esc>"
end, { expr = true, desc = "Esc twice: normal mode" })

-- <C-h/j/k/l>: to the next window, from a terminal too
for _, dir in ipairs({ "h", "j", "k", "l" }) do
  local key = "<C-" .. dir .. ">"
  map("n", key, "<C-w>" .. dir, { desc = "Window " .. dir })
  map("t", key, function()
    return floating() and key or "<Cmd>wincmd " .. dir .. "<CR>"
  end, { expr = true, desc = "Window " .. dir })
end

-- <C-/>: a terminal at the bottom, one per folder, hidden and back with the shell still
-- running (snacks). Some terminals send <C-/> as <C-_>
for _, key in ipairs({ "<C-/>", "<C-_>" }) do
  map({ "n", "t" }, key, function() Snacks.terminal.toggle() end, { desc = "Terminal" })
end

-- no line numbers or signs; typing goes to the shell when you come back to one
local group = vim.api.nvim_create_augroup("terminal", { clear = true })
vim.api.nvim_create_autocmd("TermOpen", {
  group = group,
  callback = function()
    vim.wo.number = false
    vim.wo.relativenumber = false
    vim.wo.signcolumn = "no"
    vim.cmd.startinsert()
  end,
})
vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
  group = group,
  pattern = "term://*",
  callback = function(ev)
    if vim.bo[ev.buf].buftype == "terminal" and vim.fn.jobwait({ vim.bo[ev.buf].channel }, 0)[1] == -1 then
      vim.cmd.startinsert()
    end
  end,
})
