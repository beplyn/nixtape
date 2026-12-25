# The user's programs, in users.users.<name>.packages; their config is the stowed dotfiles/
# (docs/dotfiles.md). The flake's packages.<system>.desktop and .headless are these same lists,
# for `nix profile` on another OS.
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

  # its config is the stowed dotfiles/nvim
  nvim = import ../../../packages/nvim.nix
  {
    inherit lib pkgs llm;
    ollamaPort = config.services.ollama.port;
  };

  # cowsay and cowthink roll a random cow every time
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

  # libva for VA-API: without it HEVC videos play audio over a frozen thumbnail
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

  # SVG cursors, sharp at any scale, for Hyprland; the xcursor theme is for everything else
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

  # every machine: the shell and its tools
  cli = with pkgs;
  [
    # the dotfiles: stow links them, `theme` (python) renders them
    stow
    python3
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
    # gpg-agent's, through ~/.local/bin/pinentry
    pinentry-curses
    gpg-tui
    jujutsu
    k9s
    lazygit
    lazyjournal
    lazyssh
    netspd
    ripgrep
    # the prompt; its config is the stowed dotfiles/starship
    starship
    tmux
    # the WakaTime plugins (nvim, fish) send through it to Wakapi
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

  # the toolchains, Neovim's language servers and the big apps: about 20 GB the live ISO leaves out
  heavy = with pkgs;
  [
    nvim

    # toolchains
    gcc gnumake cmake ninja gdb clang-tools ghc cabal-install cargo rustc zig go dotnet-sdk_10
    jdk gradle maven kotlin
    # C and C++: bear writes compile_commands.json for a Makefile project (`bear -- make`)
    meson pkg-config bear valgrind
    # vcpkg (docs/cpp.md); its autotools ports (libsodium, …) need these from the system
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
    # more tools
    ouch pigz hyperfine tokei license-generator tree-sitter onefetch serie glow tldr bottom cava

    # the session: Hyprland's daemons, the bar and the shell
    quickshell hyprlock hypridle hyprpaper hyprsunset hyprpolkitagent hyprshade
    pyprland cliphist wl-clipboard wl-clip-persist bibataHyprcursor lutgen
    (import ../../../packages/haku-calendar.nix { inherit pkgs; })
    (import ../../../packages/catppuccin-userstyles.nix { inherit inputs pkgs; })

    # what the scripts in ~/.local/bin call
    wl-screenrec pulseaudio libnotify jq procps socat imagemagick grim slurp wayfreeze satty
    xdg-utils rsync openssh gawk file iproute2 crudini
    # and what the bar and binds call
    brightnessctl ddcutil hyprland-guiutils
    # it lives in libexec, which the user profile doesn't link
    (writeShellScriptBin "hyprpolkitagent" ''exec ${hyprpolkitagent}/libexec/hyprpolkitagent "$@"'')

    # look: GTK, icons, cursors (Qt is the qt module below)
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
  # plain Neovim on the live ISO; the full one comes with the install
  ++ (if config.userPackagesLean then [ pkgs.neovim ] else heavy)
  ++ toys
  ++ lib.optionals gaming [ prismlauncher ];

  # Hyprland's plugins, built for this Hyprland; hyprland.lua loads them from /etc/hypr-plugins
  hyprPlugins = pkgs.symlinkJoin
  {
    name = "hyprland-plugins";
    paths = with pkgs.hyprlandPlugins;
    [
      # hyprtasking: off until it builds against Hyprland 0.57 (raybbian/hyprtasking#140)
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
      # the user profile links only these from share/; dotfiles/install.sh reads the assets there
      environment.pathsToLink = [ "/share/dotfiles-assets" ];
      # the stowed scripts, headless too: git's no-binaries hook is one; on desktops also
      # for Hyprland's binds and the bar (no login shell sets PATH there)
      environment.localBinInPath = true;
    }
    (lib.mkIf (!headless)
    {
      # a fixed path, so a session started before the switch finds them too
      environment.etc."hypr-plugins".source = "${hyprPlugins}/lib";
      # Stylix turns on qt5ct but looks its style up under "qt5ct", not "qtct", and gets none;
      # Kvantum is what dotfiles/qt configures
      qt.style = lib.mkForce "kvantum";
    })
    (lib.mkIf (!headless && !config.userPackagesLean)
    {
      environment.variables =
      {
        # vcpkg's wrapper sets it only for itself; the CMake toolchain file is found through it
        VCPKG_ROOT = "${pkgs.vcpkg}/share/vcpkg";
        # aclocal on Nix finds only automake's own macros; vcpkg's autotools ports need these
        ACLOCAL_PATH = "${pkgs.autoconf-archive}/share/aclocal:${pkgs.libtool}/share/aclocal";
      };
    })
  ];
}
