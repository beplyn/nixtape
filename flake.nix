{
  inputs =
  {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # GRUB and LUKS wallpaper; rebuild overrides it, the placeholder is bootwall/boot.png
    bootwall =
    {
      url = "path:./bootwall";
      flake = false;
    };

    spacetheme =
    {
      url = "github:SpaceTheme/Steam";
      flake = false;
    };

    # Catppuccin's site styles, in the theme's colours for Stylus (docs/dotfiles.md)
    catppuccin-userstyles =
    {
      url = "github:catppuccin/userstyles";
      flake = false;
    };

    netspd =
    {
      url = "github:TarunVishwakarma1/netspd";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix =
    {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cliamp =
    {
      url = "github:bjarneo/cliamp";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser =
    {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      # only the packages, not its HM module
      inputs.home-manager.follows = "";
    };

    nix-cachyos-kernel =
    {
      url = "github:xddxdd/nix-cachyos-kernel";
    };

    # pkgs.nur.repos.<owner>.<package> (docs/layout.md)
    nur =
    {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Local git repo (never path:, so .env/.data/target are never copied into /nix/store).
    # Keep its own nixpkgs lock so k3s reuses Glyph's tested Rust build without recompiling.
    # Commit changes in Glyph before locking/building; push to Forgejo later for portability.
    glyph =
    {
      url = "git+file:///home/beplyn/Projects/Glyph?ref=auto/phase2-plus";
    };
  };

  outputs =
    inputs@{ nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      hosts = lib.attrNames (lib.filterAttrs (n: t: t == "directory") (builtins.readDir ./hosts));
      themeTable = import ./lib/themes.nix;
      themes = lib.attrNames themeTable;
      # docs/vars.md
      vars = builtins.fromTOML (builtins.readFile ./vars/vars.toml);
      mkHost = import ./lib/mkHost.nix
      {
        inherit inputs themes themeTable;
        inherit (vars) username email domain repo;
        lan = vars.lan or { address = ""; gateway = ""; subnet = ""; };
        wgKeys = vars.wireguard or { };
        accounts = vars.accounts or { leetcode = ""; typemonkey = ""; };
      };
      nixosConfigurations = lib.listToAttrs (
        map
          (h:
          {
            name = "${h.host}-${h.theme}";
            value = mkHost { hostname = h.host; themeName = h.theme; };
          })
          (lib.cartesianProduct { host = hosts; theme = themes; })
      );

      # a host's user programs as one package, for `nix profile` elsewhere
      profileOf = name:
        let
          c = nixosConfigurations.${name};
        in
        c.pkgs.buildEnv
        {
          name = "nixtape-${name}";
          paths = c.config.userPackages;
          ignoreCollisions = true;
          pathsToLink = [ "/" ];
        };
    in
    {
      inherit nixosConfigurations;

      # desktop: chonktop's, headless: hoststop's; desktop-<theme> for another theme
      packages.x86_64-linux =
        {
          desktop = profileOf "chonktop-gruvbox";
          headless = profileOf "hoststop-gruvbox";
        }
        // lib.listToAttrs (map (t: lib.nameValuePair "desktop-${t}" (profileOf "chonktop-${t}")) themes);
    };
}
