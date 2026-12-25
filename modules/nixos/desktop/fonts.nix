{
  config,
  lib,
  pkgs,
  ...
}:

# Maple Mono NF (Stylix monospace) comes from Stylix.
{
  fonts.packages = with pkgs;
  [
    jetbrains-mono
    nerd-fonts.jetbrains-mono

    # metric-compatible stand-ins for the MS Office fonts
    liberation_ttf
    carlito
    caladea
    dejavu_fonts
    noto-fonts
    noto-fonts-color-emoji
  ]
  ++ lib.optionals config.unfree.enable
  [
    corefonts
    vista-fonts
  ];
}
