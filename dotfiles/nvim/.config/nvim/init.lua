-- Plugins: rocks.toml (rocks.nvim), each configured in lua/plugins/<name>.lua (rocks-config),
-- loaded late where rocks.toml says (rocks-lazy).
-- The rest is lua/config/. docs/neovim.md

-- for the dashboard's start-up time
vim.g.start_time = vim.uv.hrtime()

require("config.options")
require("config.keymaps")
require("config.terminal")
require("config.highlights")

local rocks_path = vim.fs.joinpath(vim.fn.stdpath("data"), "rocks")
vim.g.rocks_nvim =
{
  rocks_path = rocks_path,
  -- Nix's, not one rocks.nvim builds for itself
  luarocks_binary = "luarocks",
  -- the loader asks Nix's luarocks where it lives, a 65ms process at every start; one
  -- version of each rock, and package.path below, do without it
  enable_luarocks_loader = false,
  -- a plugin added to rocks.toml gets installed at the next start; rebuild syncs on its own
  auto_sync = not vim.g.rocks_no_auto_sync,
}
package.path = table.concat({
  package.path,
  vim.fs.joinpath(rocks_path, "share", "lua", "5.1", "?.lua"),
  vim.fs.joinpath(rocks_path, "share", "lua", "5.1", "?", "init.lua"),
}, ";")
package.cpath = table.concat({
  package.cpath,
  vim.fs.joinpath(rocks_path, "lib", "lua", "5.1", "?.so"),
  vim.fs.joinpath(rocks_path, "lib64", "lua", "5.1", "?.so"),
}, ";")
vim.opt.runtimepath:append(vim.fs.joinpath(rocks_path, "lib", "luarocks", "rocks-5.1", "rocks.nvim", "*"))

-- first start: rocks.nvim itself, then auto_sync fetches the rest. rocks-binaries has its
-- toml-edit prebuilt; luarocks can't build it (Rust)
if not pcall(require, "rocks") then
  vim.notify("Installing rocks.nvim…")
  local result = vim.system({
    "luarocks", "--lua-version=5.1", "--tree=" .. rocks_path,
    "--server=https://lumen-oss.github.io/rocks-binaries/",
    "install", "rocks.nvim",
  }):wait()
  if result.code ~= 0 then
    vim.notify("rocks.nvim failed to install:\n" .. result.stderr, vim.log.levels.ERROR)
    return
  end
  vim.notify("rocks.nvim installed; restart Neovim once the plugins are synced")
end
