{
  inputs =
  {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # the random wallpaper for GRUB and LUKS; rebuild picks it and overrides this
    # input, the placeholder is a flat frame (bootwall/boot.png)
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

    # Catppuccin's site styles, compiled in the theme's colours for Stylus (docs/dotfiles.md)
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
      # its Home Manager module isn't used, only the packages
      inputs.home-manager.follows = "";
    };

    # the CachyOS kernels, packaged for nix
    nix-cachyos-kernel =
    {
      url = "github:xddxdd/nix-cachyos-kernel";
    };

    # the Nix User Repository: pkgs.nur.repos.<owner>.<package> (docs/layout.md)
    nur =
    {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      hosts = lib.attrNames (lib.filterAttrs (n: t: t == "directory") (builtins.readDir ./hosts));
      themeTable = import ./lib/themes.nix;
      themes = lib.attrNames themeTable;
      # who and where (docs/vars.md)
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

      # a host's user programs as one package, for `nix profile` on another OS (install.sh)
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

      # the live desktop ISO that installs any host (iso/, docs/iso.md)
      liveOf = theme: (mkHost
      {
        hostname = "nixtape";
        themeName = theme;
        dir = ./iso;
      }).config.system.build.isoImage;
    in
    {
      inherit nixosConfigurations;

      # desktop: chonktop's programs, headless: hoststop's; desktop-<theme> for another theme;
      # iso: the live ISO, iso-<theme> in another theme
      packages.x86_64-linux =
        {
          desktop = profileOf "chonktop-gruvbox";
          headless = profileOf "hoststop-gruvbox";
          iso = liveOf "gruvbox";
        }
        // lib.listToAttrs (map (t: lib.nameValuePair "desktop-${t}" (profileOf "chonktop-${t}")) themes)
        // lib.listToAttrs (map (t: lib.nameValuePair "iso-${t}" (liveOf t)) themes);
    };
}
