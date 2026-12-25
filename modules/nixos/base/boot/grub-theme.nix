# Palette-built GRUB theme: panel menu, OS icons, countdown bar.
{
  config,
  lib,
  pkgs,
  subst,
  screen,
  inputs,
  ...
}:

let
  # drawn for 1080p; @pxN@ is N scaled to the boot screen
  px = lib.listToAttrs (map (n:
  {
    name = "px${toString n}";
    value = toString (n * screen.height / 1080);
  })
  [ 3 4 6 8 10 12 16 17 20 22 24 28 30 36 40 44 48 56 60 64 96 160 180 300 360 400 480 520 760 900 1000 1020 ]);

  # each OS icon gets a palette colour hashed from its name; primary is left for the
  # selected row
  iconNames = [ "nixos" "submenu" "efi" "windows" "gnu-linux" "linux" "os" "arch" "debian" "ubuntu" "fedora" "manjaro" "opensuse" "gentoo" "macosx" ];
  iconPool = builtins.filter (c: lib.toLower (lib.removePrefix "#" c) != lib.toLower config.themes.palette.primary)
    (map (n: config.themes.palette.${n}) [ "red" "orange" "yellow" "green" "cyan" "blue" "purple" ]);
  iconColour = name:
    let
      h = lib.fromHexString (builtins.substring 0 6 (builtins.hashString "md5" name));
      n = builtins.length iconPool;
    in builtins.elemAt iconPool (h - (h / n) * n);
  iconColours = lib.listToAttrs (map (n:
  {
    name = "ic_${builtins.replaceStrings [ "-" ] [ "_" ] n}";
    value = iconColour n;
  })
  iconNames);

  vars = config.themes.palette // px // iconColours //
  {
    inherit (screen) width height;
    host = config.networking.hostName;
    # JetBrains Mono Nerd Font, regular and bold
    fontRegular = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFont-Regular.ttf";
    fontBold = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFont-Bold.ttf";
    # the random wallpaper, recoloured by rebuild (flake.nix bootwall)
    bootImage = "${inputs.bootwall}/boot.png";
  };

  themeTxt = pkgs.writeText "theme.txt" (subst vars (builtins.readFile ./grub-theme.txt));
in
pkgs.runCommand "grub-theme"
{
  nativeBuildInputs = [ pkgs.imagemagick pkgs.grub2 ];
}
  (subst (vars // { inherit themeTxt; }) (builtins.readFile ./grub-theme.sh))
