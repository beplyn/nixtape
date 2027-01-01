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
| `lua/config/`           | options, keymaps, terminal, highlights                                  |
| `lua/host.lua.tmpl`     | host name, theme, palette and font, rendered by `theme` into `host.lua` |

## Day to day

| Do                    | How                                                                    |
|-----------------------|------------------------------------------------------------------------|
| add a plugin          | `:Rocks install <name>` (or `owner/repo`), or add it to `rocks.toml` and restart |
| configure it          | `lua/plugins/<name>.lua`                                               |
| update plugins        | `rebuild --update`, which commits `rocks.toml` (or `:Rocks update`); git plugins and cord are pinned: bump their `rev` / `version` by hand |
| load one late         | `event = "..."` or `cmd = "..."` on its `rocks.toml` entry (rocks-lazy) |
| a new theme           | `theme <name>`, then restart Neovim                                    |
| check health          | `nvim +checkhealth`. Headless, it never quits on its own and needs a UI for some checks: snacks starts its picker and dashboard on `UIEnter` |
| a new language server | add it to `packages/nvim.nix` and `vim.lsp.enable` in `lua/plugins/lspconfig.lua` |

`rebuild` installs and removes plugins to match `rocks.toml` after every switch, so a change
pulled from another machine applies there too. Without it, the first start installs rocks.nvim
and then the rest; restart once it's done. Opening a new filetype installs its parser and writes
it to `parsers.toml`, so commit that too.

Press `<Space>` and wait for the full menu (which-key). The main keys:

| Key            | Does                                  |
|----------------|---------------------------------------|
| `<leader>ff` / `fg` / `fb` / `fr` / `fh` / `fp` | files, grep, buffers, recent, help, projects (snacks picker) |
| `<leader>e`    | file tree (snacks explorer)           |
| `<Tab>` `<CR>`  | pick a completion, confirm it (blink.cmp); on `:` `<Tab>` takes the first, `<CR>` runs it |
| `<C-Space>` / `<C-e>` / `<C-f>` `<C-b>` | completion: open (then docs), close, scroll its docs |
| `<Tab>` / `<S-Tab>` (no menu) | next / previous snippet placeholder (function arguments) |
| `<Esc>`         | also clears the search highlight       |
| `<A-j>` / `<A-k>` | move the line or selection down / up |
| `q`             | closes help, man, quickfix, checkhealth, test output |
| `gd`, `grr`, `grn`, `gra`, `K` | definition, references, rename, code actions, hover (LSP) |
| `<leader>rn`   | rename with a live preview (inc-rename) |
| `<leader>ss` / `sS` | symbols in the file / workspace  |
| `]]` / `[[`    | next / previous use of the word under the cursor |
| `s` / `S`      | jump to a label / pick a treesitter node (flash) |
| `<leader>ha` / `hh` / `1`–`4` | harpoon: add the file, the list, jump to file 1–4 |
| `]h` / `[h`, `<leader>gs` / `gr` / `gp` / `gb` | git: next/previous change, stage, reset, preview, blame |
| `<leader>gg`   | lazygit                               |
| `<leader>or` / `oo` | run a task (CMake presets, make, cargo, …) / the task list |
| `<leader>db` / `dc` / `do` / `di` / `dO` / `dt` / `du` | debug: breakpoint, continue, over, into, out, stop, panels |
| `af` / `if`, `ac`, `aa`, `ai` | select a function, class, argument, conditional (`daf`, `cia`, …) |
| `]f` / `[f`, `]F` / `[F` | next / previous function start, end |
| `ys{motion}{char}`, `ds{char}`, `cs{old}{new}`, visual `S` | surround: add, delete, change (nvim-surround) |
| `<leader>cr` / `dr` / `ce` / `cx` | Rust: run, debug (cargo targets), expand macro, explain error |
| `gc` / `gcc`   | comment (Neovim's own)                |
| `<C-/>`        | terminal at the bottom, hidden and back (one per folder) |
| `<Esc><Esc>`   | terminal to normal mode (one `Esc` goes to the shell) |
| `<C-h/j/k/l>`  | next window, from a terminal too       |

Terminals: no line numbers, typing goes to the shell when you enter one, and floating ones
(lazygit) keep every key. `nvim file` in a terminal opens the file here rather than a Neovim
inside this one, and `git commit` waits for the message buffer to close (flatten.nvim).

`y` and `p` use the system clipboard; `p` over a selection keeps what you yanked. `:q` with
unsaved changes asks, `:s` previews its matches, files changed outside reload when you come
back, and a file opens where you left it.

Diagnostics: short text at the end of each line; the cursor's line shows every message in full
below it.

## Formatting

Saving formats the file with braces on their own line (Allman) where the formatter can:

| Language                      | Formatter                                                |
|-------------------------------|----------------------------------------------------------|
| C, C++, C#, Java, JS, TS      | clang-format with `~/.clang-format` (`dotfiles/dev/`); a project's own wins |
| Rust                          | nightly rustfmt (`brace_style` is unstable), from `NVIM_RUSTFMT` |
| shell                         | `shfmt -i 2 -fn`                                         |
| fish                          | `fish_indent`                                            |
| Kotlin                        | `ktlint`, in Kotlin's own style                          |
| Go, Zig, Haskell, Markdown    | the language server, in the language's own style         |
| CMake                         | neocmakelsp                                              |
| Nix, Lua, QML                 | not formatted: no formatter does Allman braces for them  |

## Debugging

`lldb-dap` for C, C++ and Zig (it asks for the built program), Rust through rustaceanvim
(`<leader>dr` picks a cargo target and builds it), `dlv` for Go (this file,
or this package's tests), and Java through jdtls's java-debug bundle (nvim-jdtls lists the
project's main classes; code changes apply on save while it runs). Kotlin has no debugger set up.
`<leader>db` sets a breakpoint, `<leader>dc` starts; the panels open and close with the session.

## From Nix

The wrapper puts the tools after your PATH, so a dev shell's own toolchain wins, and sets:

| Variable            | For                                                            |
|---------------------|----------------------------------------------------------------|
| `NVIM_CORD_SERVER`  | cord.nvim's server, built by Nix                               |
| `NVIM_SQLITE`       | libsqlite3 for the snacks picker's frecency and history        |
| `NVIM_JAVA_DEBUG`   | java-debug's jar, the bundle jdtls loads for debugging Java    |
| `NVIM_RUSTFMT`      | nightly rustfmt, for the formatting above; plain `rustfmt` on PATH is stable |
| `NVIM_LSP_AI_MODEL` | lsp-ai's completion model; only where `llm.enable`             |
| `NVIM_OLLAMA_PORT`  | Ollama's port for lsp-ai; only where `llm.enable`              |

## Gotchas

- **The luarocks loader is off** (`enable_luarocks_loader` in `init.lua`). With Nix's luarocks
  it runs `luarocks which` at every start (65ms of ~200). It's only needed for two versions of one
  rock side by side; `init.lua` puts the rocks tree on `package.path` itself.
- **luarocks is Nix's, by full path** (`init.lua`). rocks.nvim puts its tree's `bin` first on PATH, and
  the `luarocks` there points at the store it was installed with, which `gc` deletes.
- **`lua/sync.lua`** is the sync `rebuild` runs. rocks.nvim never calls back when a sync crashes, which
  left `rebuild` waiting out its 15 minutes; this prints the error and quits.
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
  rocks. `tree-sitter-cpp` is pinned because neotest-gtest needs it when it loads. Its tags
  (`v0.10.0`) are from the archived `master` branch, so it's pinned to a commit on `main`.
- **Git plugins are pinned** (`rev` and `pin = true`). rocks-git's update rewrites an entry
  without its `event` / `cmd` and takes the newest tag; its sync never changes the branch of a
  checkout. `lua/check.lua` reports a checkout that isn't at its `rev`.
- **A treesitter query that doesn't fit its parser** gives that file Vim's syntax highlighting
  instead of an error (`lua/plugins/treesitter.lua`); `rebuild` names the language.
- **jdtls** starts below a `pom.xml`, `build.gradle(.kts)` or `.git`, with one workspace per
  project folder name in `~/.cache/jdtls`; the first start indexes the JDK and takes a while.
  nvim-jdtls is `opt` in `rocks.toml`: `lua/plugins/dap.lua` loads it with nvim-dap.
- **Rust** is rustaceanvim's, not lspconfig's `rust_analyzer`: it starts rust-analyzer itself,
  also on a lone `.rs` file, and is neotest's Rust adapter.
- **`lua/check.lua`** is the start-up check `rebuild` runs: `nvim --headless -c "lua require('check')"`
  loads every plugin, prints the errors, and exits with their count.
- **checkhealth** has a few warnings by design: blink always prints one, which-key lists
  operators that overlap (`gc`/`gcc`, `ys`/`yss`), overseer names make and cargo outside such a
  project, and snacks lists its image module (off) with the tools it would want.
  `vim.tbl_flatten` and `vim.F.if_nil` are copied in `options.lua` so plugins still calling them
  don't warn (they're gone in Neovim 0.15); icons are mini.icons, standing in for web-devicons.
- **lua_ls** is pointed at Neovim's runtime, libuv and the rocks tree in `lspconfig.lua`.
  lazydev.nvim did nothing here: `vim` and `Snacks` stayed undefined.
- **Indent guides and word highlights** are snacks' (`indent`, `words`); indent-blankline and
  vim-illuminate are gone.
- **csharp-ls** gets .NET 11 put ahead of your PATH (it needs it; desktops have `dotnet-sdk_10`).
