# Neovim

Plain Lua config in `dotfiles/nvim/.config/nvim/`, stowed like the rest. Plugins come from
[rocks.nvim](https://github.com/lumen-oss/rocks.nvim); the language servers, luarocks and a
compiler come from Nix (`packages/nvim.nix`, a wrapper around `pkgs.neovim`). Desktop hosts
only; hoststop has `vim`.

| File                    | What it is                                                              |
|-------------------------|-------------------------------------------------------------------------|
| `init.lua`              | loads `lua/config/`, points rocks.nvim at its tree, installs it once    |
| `rocks.toml`            | the plugins, their versions, and when each loads (`event`, `cmd`)       |
| `parsers.toml`          | treesitter parsers, added as their filetypes are first opened           |
| `lua/plugins/<name>.lua`| one plugin's setup, run by rocks-config (name minus `.nvim` / `nvim-`)  |
| `lua/config/`           | options, keymaps, highlights                                            |
| `lua/host.lua.tmpl`     | host name, theme, palette and font, rendered by `theme` into `host.lua` |

## Day to day

| Do                    | How                                                                    |
|-----------------------|------------------------------------------------------------------------|
| add a plugin          | `:Rocks install <name>` (or `owner/repo`), or add it to `rocks.toml` and restart |
| configure it          | `lua/plugins/<name>.lua`                                               |
| update plugins        | `rebuild --update`, then commit `rocks.toml` (or `:Rocks update`)      |
| load one late         | `event = "..."` or `cmd = "..."` on its `rocks.toml` entry (rocks-lazy) |
| a new theme           | `theme <name>`, then restart Neovim                                    |
| a new language server | add it to `packages/nvim.nix` and `vim.lsp.enable` in `lua/plugins/lspconfig.lua` |

`rebuild` installs and removes plugins to match `rocks.toml` after every switch, so a change
pulled from another machine applies there too. Without it, the first start installs rocks.nvim
and then the rest; restart once it's done. Opening a new filetype installs its parser and writes
it to `parsers.toml`, so commit that too.

| Key            | Does                                  |
|----------------|---------------------------------------|
| `<Space>`      | the leader                            |
| `<leader>ff` / `fg` / `fb` | files, grep, buffers (snacks picker) |
| `<leader>e`    | file tree (snacks explorer)           |
| `<Tab>` `<CR>` | pick a completion, confirm it (blink.cmp) |
| `gc` / `gcc`   | comment (Neovim's own)                |

## From Nix

The wrapper puts the tools after your PATH, so a dev shell's own toolchain wins, and sets:

| Variable            | For                                                            |
|---------------------|----------------------------------------------------------------|
| `NVIM_CORD_SERVER`  | cord.nvim's server, built by Nix                               |
| `NVIM_LSP_AI_MODEL` | lsp-ai's completion model; only where `llm.enable`             |
| `NVIM_OLLAMA_PORT`  | Ollama's port for lsp-ai; only where `llm.enable`              |

## Gotchas

- **rocks.nvim's own install** uses the rocks-binaries server: its `toml-edit` dependency builds
  with Rust through a luarocks backend that Nix's luarocks can't load.
- **cord.nvim** stays at nixpkgs' version (`vimPlugins.cord-nvim`) in `rocks.toml`, because
  the server comes from Nix. Bump both together. On the very first start it downloads a server
  of its own before its config is loaded; that copy is unused afterwards.
- **blink.cmp** comes from git at `v1.10.2`: its rock needs `friendly-snippets`, which isn't
  on luarocks, and v2 (`main`) needs `blink.lib` and a new config. It downloads its Rust matcher
  on first use (it loads fine on NixOS) and uses the Lua one until then. It isn't lazy, because
  the LSP capabilities come from it.
- **nvim-treesitter** (`main`) is there for its indentexpr and its queries; the parsers are
  rocks. `tree-sitter-cpp` is pinned because neotest-gtest needs it when it loads.
- **csharp-ls** gets .NET 11 put ahead of your PATH (it needs it; desktops have `dotnet-sdk_10`).
