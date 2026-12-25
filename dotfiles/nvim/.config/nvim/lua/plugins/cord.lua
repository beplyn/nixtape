-- discord presence, picked up by equibop's arrpc
local server = vim.env.NVIM_CORD_SERVER

require("cord").setup({
  display = { theme = "atom" },
  -- server from Nix (packages/nvim.nix); else cord fetches its own
  advanced = server and { server = { executable_path = server, update = "none" } } or nil,
})
