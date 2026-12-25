# Neovim with what dotfiles/nvim needs on PATH (docs/neovim.md). `llm` adds lsp-ai.
{
  lib,
  pkgs,
  llm,
  ollamaPort,
}:

let
  tools = with pkgs;
  [
    # rocks.nvim (Lua 5.1 = LuaJIT's ABI); a compiler for parsers and fzf-native
    lua51Packages.luarocks
    lua5_1
    gcc
    gnumake
    tree-sitter
    git
    curl
    unzip

    fd
    ripgrep
    # the snacks explorer trashes with it
    trash-cli

    # lua/plugins/lspconfig.lua
    clang-tools
    # clangd asks `clang` for libc headers when there's no compile_commands.json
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
    # Java (jdtls on the JDK) and Kotlin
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

  # csharp-ls needs .NET 11 but takes the first dotnet on PATH
  csharp-ls' = pkgs.symlinkJoin
  {
    name = "csharp-ls";
    paths = [ pkgs.csharp-ls ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = "wrapProgram $out/bin/csharp-ls --prefix PATH : ${pkgs.dotnet-sdk_11}/bin";
  };

  # only qmlls; a dev shell's own Qt comes first on PATH
  qmlls = pkgs.linkFarm "qmlls" [ { name = "bin/qmlls"; path = "${pkgs.qt6.qtdeclarative}/bin/qmlls"; } ];

  # brace_style is nightly-only
  rustfmt = pkgs.rustfmt.override { asNightly = true; };

  # cord.nvim's server, at rocks.toml's version. Its deny(warnings) breaks on new rustc
  # lints, so lints only warn
  cord = pkgs.vimPlugins.cord-nvim.passthru.cord-server.overrideAttrs (old:
  {
    env = (old.env or { }) // { RUSTFLAGS = "--cap-lints warn"; };
  });

  # sqlx-postgres 0.7.4 leaves recv_expect's type to inference; Rust 1.100 infers `!`
  # (rust-lang/rust#148922), which has no Decode. Pin `()`; drop once nixpkgs' lsp-ai builds
  lsp-ai = pkgs.lsp-ai.overrideAttrs (old:
  {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.perl ];
    postPatch = (old.postPatch or "") + ''
      for crate in "$NIX_BUILD_TOP"/*-vendor/source-registry-*/sqlx-postgres-0.7.4; do
        perl -0pi -e 's/recv_expect\((MessageFormat::(?:ReadyForQuery|CommandComplete|ParseComplete))\)(\s*)\.await\?;/recv_expect::<()>($1)$2.await?;/g' \
          "$crate/src/copy.rs" "$crate/src/connection/executor.rs"
      done
    '';
  });

  # java-debug bundle for nvim-jdtls (lua/plugins/dap.lua)
  javaDebug = "${pkgs.vscode-extensions.vscjava.vscode-java-debug}/share/vscode/extensions/vscjava.vscode-java-debug/server";
in
pkgs.symlinkJoin
{
  name = "nvim-${pkgs.neovim.version}";
  paths = [ pkgs.neovim ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  # suffix: a dev shell's toolchain comes first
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
