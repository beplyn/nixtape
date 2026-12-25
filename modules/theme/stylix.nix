{
  config,
  lib,
  pkgs,
  themeName,
  themeTable,
  headless,
  ...
}:

let
  theme = themeTable.${themeName};
  scheme = "${pkgs.base16-schemes}/share/themes/${theme.scheme}.yaml";
  # base0D (blue) and base0E (accent) both take the primary
  withPrimary = pkgs.runCommand "${theme.scheme}-${theme.primary or "base"}" { }
    ''
      mkdir $out
      sed -e 's/^  base0D: .*/  base0D: "#${theme.primary}" # primary/' \
          -e 's/^  base0E: .*/  base0E: "#${theme.primary}" # accent/' \
          ${scheme} > $out/${theme.scheme}.yaml
    '';
in
{
  stylix =
  {
    enable = true;
    # stylix has no 27.05 release yet
    enableReleaseChecks = false;
    polarity = "dark";
    image = lib.mkIf (!headless) (import ./wallpaper.nix { inherit config pkgs; });
    base16Scheme = if theme ? primary then "${withPrimary}/${theme.scheme}.yaml" else scheme;
    targets = lib.mkMerge
    [
      # own theme: modules/nixos/base/boot/grub-theme.nix
      { grub.enable = false; }
      (lib.mkIf headless
      {
        gtk.enable = false;
        qt.enable = false;
        gnome.enable = false;
        font-packages.enable = false;
        fontconfig.enable = false;
      })
    ];
    # JetBrains Mono everywhere, matching terminal, greeter and boot screens
    fonts.monospace =
    {
      name = "JetBrainsMono Nerd Font";
      package = pkgs.nerd-fonts.jetbrains-mono;
    };
    fonts.sansSerif =
    {
      name = "JetBrainsMono Nerd Font";
      package = pkgs.nerd-fonts.jetbrains-mono;
    };
    fonts.serif =
    {
      name = "JetBrainsMono Nerd Font";
      package = pkgs.nerd-fonts.jetbrains-mono;
    };
    opacity.terminal = 0.80;
    opacity.desktop = 0.82;
    cursor = lib.mkIf (!headless)
    {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
    };
    icons = lib.mkIf (!headless)
    {
      enable = true;
      package = pkgs.papirus-icon-theme.override { color = theme.folder; };
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };
  };
}
