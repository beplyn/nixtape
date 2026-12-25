# Neovim with what its config (dotfiles/nvim, docs/neovim.md) needs on PATH: language servers,
# luarocks and a compiler. `llm` turns on lsp-ai.
{
  lib,
  pkgs,
  llm,
  ollamaPort,
}:

let
  tools = with pkgs;
  [
    # rocks.nvim (Lua 5.1 is LuaJIT's ABI); a compiler for parsers and fzf-native
    lua51Packages.luarocks
    lua5_1
    gcc
    gnumake
    tree-sitter
    git
    curl
    unzip

    # the snacks picker
    fd
    ripgrep
    # the snacks explorer deletes to the trash with it
    trash-cli

    # language servers (lua/plugins/lspconfig.lua)
    clang-tools
    # clangd's guess for a file with no compile_commands.json is `clang <file>`; it asks this
    # one for libc's headers
    clang
    haskell-language-server
    ghc
    # neotest-haskell, for Stack projects
    stack
    rust-analyzer
    cargo
    rustc
    rustfmt
    shfmt
    lldb
    delve
    lua-language-server
    zls
    fish-lsp
    bash-language-server
    csharp-ls'
    gopls
    golangci-lint
    golangci-lint-langserver
    gotools
    # Java (jdtls runs on the JDK) and Kotlin; ktlint formats Kotlin
    jdt-language-server
    jdk
    kotlin-language-server
    ktlint
    marksman
    nixd
    neocmakelsp
    qmlls
  ]
  ++ lib.optional llm.enable lsp-ai;

  # csharp-ls runs on .NET 11 but takes the first dotnet on PATH (dotnet-sdk_10 on desktops)
  csharp-ls' = pkgs.symlinkJoin
  {
    name = "csharp-ls";
    paths = [ pkgs.csharp-ls ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = "wrapProgram $out/bin/csharp-ls --prefix PATH : ${pkgs.dotnet-sdk_11}/bin";
  };

  # only qmlls of Qt's QML tools; a dev shell's own Qt comes first on PATH
  qmlls = pkgs.linkFarm "qmlls" [ { name = "bin/qmlls"; path = "${pkgs.qt6.qtdeclarative}/bin/qmlls"; } ];

  # braces on their own line (brace_style) is a nightly-only rustfmt option
  rustfmt = pkgs.rustfmt.override { asNightly = true; };

  # cord.nvim's server; rocks.toml keeps the plugin at its version. Its #![deny(warnings)] fails
  # the build on every lint a newer rustc adds (unreachable_code in 2.3.29), so lints only warn
  cord = pkgs.vimPlugins.cord-nvim.passthru.cord-server.overrideAttrs (old:
  {
    env = (old.env or { }) // { RUSTFLAGS = "--cap-lints warn"; };
  });

  # java-debug, the jdtls bundle nvim-jdtls debugs Java through (lua/plugins/dap.lua)
  javaDebug = "${pkgs.vscode-extensions.vscjava.vscode-java-debug}/share/vscode/extensions/vscjava.vscode-java-debug/server";
in
pkgs.symlinkJoin
{
  name = "nvim-${pkgs.neovim.version}";
  paths = [ pkgs.neovim ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  # suffix: a project's own toolchain (a dev shell) comes first
  postBuild = ''
    wrapProgram $out/bin/nvim \
      --suffix PATH : ${lib.makeBinPath tools} \
      --set NVIM_CORD_SERVER ${cord} \
      --set NVIM_RUSTFMT ${rustfmt}/bin/rustfmt \
      --set NVIM_SQLITE ${pkgs.sqlite.out}/lib/libsqlite3.so \
      --set NVIM_JAVA_DEBUG "$(echo ${javaDebug}/com.microsoft.java.debug.plugin-*.jar)" \
      ${lib.optionalString llm.enable ''
        --set NVIM_LSP_AI_MODEL ${lib.escapeShellArg llm.completionModel} \
        --set NVIM_OLLAMA_PORT ${toString ollamaPort}
      ''}
  '';
  meta.mainProgram = "nvim";
}
