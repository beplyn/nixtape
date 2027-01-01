-- Plugins: rocks.toml (rocks.nvim), configured in lua/plugins/<name>.lua (rocks-config),
-- lazy-loaded per rocks.toml (rocks-lazy). The rest is lua/config/. docs/neovim.md

-- dashboard start-up time
vim.g.start_time = vim.uv.hrtime()

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.terminal")
require("config.highlights")

local rocks_path = vim.fs.joinpath(vim.fn.stdpath("data"), "rocks")
-- Nix's luarocks by full path. rocks.nvim puts its tree's bin first on PATH, and the luarocks
-- there stops working once gc deletes the Lua it was installed with
local luarocks = "luarocks"
for dir in vim.gsplit(vim.env.PATH or "", ":", { trimempty = true }) do
  local bin = vim.fs.joinpath(dir, "luarocks")
  if not vim.startswith(bin, rocks_path .. "/") and vim.fn.executable(bin) == 1 then
    luarocks = bin
    break
  end
end
vim.g.rocks_nvim =
{
  rocks_path = rocks_path,
  luarocks_binary = luarocks,
  -- the loader would ask Nix's luarocks where it lives (65ms each start); one version per
  -- rock plus package.path below avoid that
  enable_luarocks_loader = false,
  -- rocks added to rocks.toml install at the next start; rebuild syncs on its own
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

-- first start: rocks.nvim, then auto_sync fetches the rest. rocks-binaries has toml-edit
-- prebuilt; luarocks can't build it (Rust)
if not pcall(require, "rocks") then
  vim.notify("Installing rocks.nvim…")
  local result = vim.system({
    luarocks, "--lua-version=5.1", "--tree=" .. rocks_path,
    "--server=https://lumen-oss.github.io/rocks-binaries/",
    "install", "rocks.nvim",
  }):wait()
  if result.code ~= 0 then
    vim.notify("rocks.nvim failed to install:\n" .. result.stderr, vim.log.levels.ERROR)
    return
  end
  vim.notify("rocks.nvim installed; restart Neovim once the plugins are synced")
end
