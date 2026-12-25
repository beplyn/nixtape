# The user's programs; config is the stowed dotfiles/ (docs/dotfiles.md). The flake's
# packages.<system>.desktop and .headless are these lists, for `nix profile` elsewhere.
{
  config,
  inputs,
  lib,
  pkgs,
  username,
  headless,
  themeName,
  themeTable,
  ...
}:

let
  gaming = config.gaming.enable or false;
  llm = config.llm;
  unfree = config.unfree.enable;

  browsers = import ../../../packages/browsers.nix { inherit inputs lib pkgs; };

  assets = import ../../../packages/assets.nix
  {
    inherit gaming headless inputs lib pkgs;
    inherit (browsers) sine;
  };

  nvim = import ../../../packages/nvim.nix
  {
    inherit lib pkgs llm;
    ollamaPort = config.services.ollama.port;
  };

  # random cow every time
  cowsay = pkgs.symlinkJoin
  {
    name = "cowsay-random";
    paths = [ pkgs.cowsay ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for b in cowsay cowthink; do
        wrapProgram "$out/bin/$b" --add-flags -r
      done
    '';
  };

  # libva for VA-API: without it HEVC plays audio over a frozen frame
  equibop = pkgs.symlinkJoin
  {
    name = "equibop-vaapi";
    paths = [ pkgs.equibop ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/equibop --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.libva ]}
    '';
  };

  openclaw = pkgs.symlinkJoin
  {
    name = "openclaw-nix-mode";
    paths = [ pkgs.openclaw ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for b in $out/bin/*; do
        wrapProgram $b --set OPENCLAW_NIX_MODE 1
      done
    '';
  };

  # SVG cursors for Hyprland; xcursor for everything else
  bibataHyprcursor = pkgs.stdenvNoCC.mkDerivation
  {
    pname = "bibata-hyprcursor";
    version = "1.1";
    src = pkgs.fetchzip
    {
      url = "https://github.com/LOSEARDES77/Bibata-Cursor-hyprcursor/releases/download/v1.1/hypr_Bibata-Modern-Classic.tar.gz";
      hash = "sha256-bR7Op9gtadeVt4ohqkkfK3QqD8iA0kcNwWEdEoZjPKU=";
      stripRoot = false;
    };
    installPhase = ''
      mkdir -p $out/share/icons/Bibata-Modern-Classic
      cp -r manifest.hl hyprcursors $out/share/icons/Bibata-Modern-Classic/
    '';
  };

  cli = with pkgs;
  [
    # stow links dotfiles, `theme` renders them
    stow
    # just its out: NixOS would add its docs, which fail to build (Sphinx) in 3.14.11
    (symlinkJoin { name = "python3-${python3.version}"; paths = [ python3 ]; })
    assets

    atuin
    bat
    btop
    eza
    fastfetch
    fd
    fzf
    git
    gnupg
    # gpg-agent's, via ~/.local/bin/pinentry
    pinentry-curses
    gpg-tui
    jujutsu
    k9s
    lazygit
    lazyjournal
    lazyssh
    netspd
    ripgrep
    starship
    tmux
    # WakaTime plugins (nvim, fish) send to Wakapi through it
    wakatime-cli
    (yazi.override { extraPackages = [ glow lazygit ouch starship wl-clipboard ]; })

    _7zz
    curl
    nix-output-monitor
    unzip
    zip
  ]
  ++ lib.optionals unfree [ claude-code antigravity-cli ]
  ++ lib.optionals llm.enable [ openclaw opencode mcp-searxng ];

  toys = with pkgs;
  [
    sl lolcat toilet figlet cowsay ponysay fortune cmatrix pipes-rs asciiquarium-transparent cbonsai
    nyancat genact lavat tty-clock terminal-parrot globe-cli neo boxes dotacat gti krabby cfonts bb
    # games
    bastet nsnake moon-buggy ninvaders _2048-in-terminal nudoku tty-solitaire ttyper
  ];

  # toolchains, language servers and big apps: ~20 GB the live ISO leaves out
  heavy = with pkgs;
  [
    nvim

    # toolchains
    gcc gnumake cmake ninja gdb clang-tools ghc cabal-install cargo rustc zig go dotnet-sdk_10
    jdk gradle maven kotlin
    # bear writes compile_commands.json for Makefiles (`bear -- make`)
    meson pkg-config bear valgrind
    # vcpkg (docs/cpp.md); its autotools ports need these
    vcpkg autoconf autoconf-archive automake libtool gnum4
    golangci-lint gotools

    telegram-desktop
    protonmail-desktop
    libreoffice
    hunspell
    hunspellDicts.en_GB-ise
    hunspellDicts.hu_HU
    quickemu
    quickgui
    spice-gtk
    virt-viewer
  ];

  desktop = with pkgs;
  [
    ouch pigz hyperfine tokei license-generator tree-sitter onefetch serie glow tldr bottom cava

    # the session: Hyprland daemons, bar and shell
    quickshell hyprlock hypridle hyprpaper hyprsunset hyprpolkitagent hyprshade
    pyprland cliphist wl-clipboard wl-clip-persist bibataHyprcursor lutgen
    (import ../../../packages/haku-calendar.nix { inherit pkgs; })
    (import ../../../packages/catppuccin-userstyles.nix { inherit inputs pkgs; })

    # called by ~/.local/bin scripts
    wl-screenrec pulseaudio libnotify jq procps socat imagemagick grim slurp wayfreeze satty
    xdg-utils rsync openssh gawk file iproute2 crudini
    # and by the bar and binds
    brightnessctl ddcutil hyprland-guiutils
    # it's in libexec, which the profile doesn't link
    (writeShellScriptBin "hyprpolkitagent" ''exec ${hyprpolkitagent}/libexec/hyprpolkitagent "$@"'')

    # look: GTK, icons, cursors (Qt in the qt module)
    adw-gtk3 bibata-cursors
    (papirus-icon-theme.override { color = themeTable.${themeName}.folder; })

    # apps
    browsers.zen
    browsers.librewolf
    browsers.librewolfIcon
    kitty
    wezterm
    equibop
    dino
    cliamp
    mpv
    zathura
    loupe
    file-roller
    syncthing
    syncthingtray
  ]
  # plain Neovim on the live ISO
  ++ (if config.userPackagesLean then [ pkgs.neovim ] else heavy)
  ++ toys
  ++ lib.optionals gaming [ prismlauncher ];

  # Hyprland plugins for this Hyprland, loaded from /etc/hypr-plugins
  hyprPlugins = pkgs.symlinkJoin
  {
    name = "hyprland-plugins";
    paths = with pkgs.hyprlandPlugins;
    [
      # hyprtasking: off until it builds on Hyprland 0.57 (raybbian/hyprtasking#140)
      hyprfocus
      borders-plus-plus
    ];
  };
in
{
  options.userPackagesLean = lib.mkEnableOption "leaving the toolchains, Neovim's language servers and the big apps out (the live ISO)";

  options.userPackages = lib.mkOption
  {
    type = lib.types.listOf lib.types.package;
    readOnly = true;
    description = "The user's programs on this machine (also the flake's packages for nix profile).";
  };

  config = lib.mkMerge
  [
    {
      userPackages = cli ++ lib.optionals (!headless) desktop;
      users.users.${username}.packages = config.userPackages;
      # the profile links only these from share/; dotfiles/install.sh reads assets there
      environment.pathsToLink = [ "/share/dotfiles-assets" ];
      # stowed scripts, headless too (git's no-binaries hook); on desktops also for
      # Hyprland binds and the bar, where no login shell sets PATH
      environment.localBinInPath = true;
    }
    (lib.mkIf (!headless)
    {
      # fixed path, so sessions from before the switch find them
      environment.etc."hypr-plugins".source = "${hyprPlugins}/lib";
      # Stylix enables qt5ct but looks under "qt5ct", not "qtct"; Kvantum is what dotfiles/qt sets
      qt.style = lib.mkForce "kvantum";
    })
    (lib.mkIf (!headless && !config.userPackagesLean)
    {
      environment.variables =
      {
        # vcpkg's wrapper sets it only for itself; the CMake toolchain needs it
        VCPKG_ROOT = "${pkgs.vcpkg}/share/vcpkg";
        # Nix's aclocal finds only automake's macros; vcpkg's autotools ports need these
        ACLOCAL_PATH = "${pkgs.autoconf-archive}/share/aclocal:${pkgs.libtool}/share/aclocal";
      };
    })
  ];
}
