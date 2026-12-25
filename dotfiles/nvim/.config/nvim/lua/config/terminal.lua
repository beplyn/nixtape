-- Neovim's terminal. Floating ones (lazygit) keep every key for their program.
local map = vim.keymap.set

local function floating()
  return vim.api.nvim_win_get_config(0).relative ~= ""
end

-- Esc twice quickly: normal mode; the first still reaches the shell (vi mode, fzf)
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

-- <C-h/j/k/l>: next window, from terminals too
for _, dir in ipairs({ "h", "j", "k", "l" }) do
  local key = "<C-" .. dir .. ">"
  map("n", key, "<C-w>" .. dir, { desc = "Window " .. dir })
  map("t", key, function()
    return floating() and key or "<Cmd>wincmd " .. dir .. "<CR>"
  end, { expr = true, desc = "Window " .. dir })
end

-- <C-/>: a bottom terminal per folder, toggled with the shell kept running (snacks).
-- Some terminals send <C-/> as <C-_>
for _, key in ipairs({ "<C-/>", "<C-_>" }) do
  map({ "n", "t" }, key, function() Snacks.terminal.toggle() end, { desc = "Terminal" })
end

-- no numbers or signs; typing goes to the shell on return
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
