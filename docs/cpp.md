# C++

What the machines give a C++ project, and a cheat sheet for setting one up yourself. The
project brings its own compilers and libraries through a dev shell; nothing here is a template.

## What's already there

| Piece | Where |
|-------|-------|
| direnv + nix-direnv: a folder's `.envrc` with `use flake` loads its dev shell on `cd` (run `direnv allow` once) | `modules/nixos/base/shell/default.nix` |
| clangd (Neovim): asks Nix's compilers for their headers, runs the project's `.clang-tidy`, indexes in the background, never adds `#include`s | `lua/plugins/lspconfig.lua` |
| `~/.config/clangd/config.yaml`: drops GCC's C++-modules flags clangd can't read | `dotfiles/dev/` |
| `~/.clang-format`: LLVM with Allman braces; formats on save, a project's own wins | `dotfiles/dev/` |
| neocmakelsp for `CMakeLists.txt`, qmlls for QML (not formatted on save) | `packages/nvim.nix` |
| `<leader>or`: tasks from your `CMakePresets.json` (configure, build, test, workflow per preset) | `lua/overseer/template/cmake-presets.lua` |
| lldb-dap (`<leader>db`, `<leader>dc`), neotest-gtest (`:Neotest`) | [neovim.md](neovim.md) |
| meson, pkg-config, bear (`bear -- make` writes `compile_commands.json`), valgrind | `modules/nixos/user/default.nix` |
| vcpkg, with `VCPKG_ROOT` and the autotools its ports build with (below) | `modules/nixos/user/default.nix` |

Start Neovim from inside the project (after direnv loaded the shell): the shell's `clangd`,
`cmake` and compilers then come before the editor's own. clangd needs
`compile_commands.json`: set `CMAKE_EXPORT_COMPILE_COMMANDS=ON`, and if the build folder isn't
`build/`, point a `.clangd` at it (`CompileFlags: CompilationDatabase: build/debug`). A lone
file without one is read as `clang <file>`, from the editor's own `clang`, so `<stdlib.h>` and
friends still resolve.

## Libraries from vcpkg

vcpkg builds each library from source with your compilers, so nothing prebuilt meets NixOS's
missing `/usr/lib`. A project lists its libraries in `vcpkg.json`, next to `CMakeLists.txt`:

```fish
vcpkg new --application        # vcpkg.json + vcpkg-configuration.json (the pinned registry)
vcpkg add port libsodium       # or openssl, botan, cryptopp, mbedtls, monocypher, libgcrypt
vcpkg search crypto            # what else there is
cmake -B build -G Ninja -DCMAKE_TOOLCHAIN_FILE=$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake
```

The configure step builds what `vcpkg.json` lists into `build/vcpkg_installed/`; the first
build of each takes a minute, later ones come from `~/.cache/vcpkg/archives`. vcpkg prints the
`find_package` / `target_link_libraries` lines for each; libsodium's are
`find_package(unofficial-sodium CONFIG REQUIRED)` and `unofficial-sodium::sodium`. Put the
toolchain file in a `CMakePresets.json` (`"toolchainFile": "$env{VCPKG_ROOT}/scripts/buildsystems/vcpkg.cmake"`)
so `<leader>or` and clangd use it too.

| Gotcha | Why |
|--------|-----|
| `VCPKG_ROOT` and `ACLOCAL_PATH` are set system-wide | vcpkg's wrapper sets the root only for itself; aclocal on Nix doesn't see autoconf-archive's and libtool's macros, which autotools ports (libsodium) check for |
| `vcpkg-readonly: true`, downloads and build trees in `~/.vcpkg/root` | the registry in `VCPKG_ROOT` is in the Nix store |
| Commit `vcpkg-configuration.json` | its `baseline` pins every library's version; `vcpkg x-update-baseline` moves it |
| A dev shell's libraries and vcpkg's together | pick one per project: the headers of one copy can meet the library of the other |

For cryptography, start with libsodium: it is hard to misuse. The cryptography row below
still applies.

## Cheat sheet

**Warnings**, every build:
`-Wall -Wextra -Wpedantic -Wshadow -Wconversion -Wsign-conversion -Wnull-dereference
-Wold-style-cast -Wformat=2 -Wimplicit-fallthrough`, later `-Werror`. Build with GCC and Clang
now and then: each warns about things the other misses.

**Sanitizers**, the debug build (they stop the program at the bad line):

| Flag | Catches | Note |
|------|---------|------|
| `-fsanitize=address,undefined -fno-omit-frame-pointer` | out of bounds, use after free, overflow, null, bad casts | every debug build |
| `-fsanitize=thread` | data races | its own build; not with ASan |
| `-fsanitize=memory` | reads of uninitialised memory | Clang only, everything built with it |
| `-D_GLIBCXX_ASSERTIONS` | `vector[i]`, `optional` and the like misused | libstdc++ |

**Static analysis:** a `.clang-tidy` with `bugprone-*`, `clang-analyzer-*`,
`cppcoreguidelines-*`, `cert-*`, `performance-*`, `modernize-*` (clangd shows them live; the
`clang-analyzer` ones run fully only through `clang-tidy` itself, e.g. `CMAKE_CXX_CLANG_TIDY`);
`cppcheck --project=build/debug/compile_commands.json`; GCC's `-fanalyzer`.

**Runtime:** Valgrind (no rebuild, slower, not with ASan); lldb.

**Tests and fuzzing:** GoogleTest with `gtest_discover_tests`; libFuzzer
(`-fsanitize=fuzzer,address`, Clang) on anything that parses input; coverage with `llvm-cov` or
`gcovr`.

**Build:** CMake + Ninja, `CMakePresets.json` with a sanitizer debug preset and a release one.

## Per kind of project

| | Watch for | Add |
|---|---|---|
| HTTP server | data races, untrusted input | ThreadSanitizer, a fuzzer on the request parser, `hurl` for API tests, `oha` for load |
| Qt desktop | object lifetimes, Qt-specific mistakes | `clazy` (Qt's clang checks), `qmlls`/`qmllint` from the shell's Qt, an ASan suppression file for Qt's own leaks, `wrapQtAppsHook` in the Nix package |
| Cryptography | timing leaks, uninitialised memory, API misuse | libsodium (don't write your own primitives), fuzzing + MemorySanitizer, Wycheproof test vectors, `-ftrivial-auto-var-init=zero`, `sodium_memzero` for secrets |

## Not set up

**rr** (record and replay) needs an MSR bit set at every boot on Zen CPUs (rr's
`scripts/zen_workaround.py`) and `kernel.perf_event_paranoid = 1`; left out for now.
