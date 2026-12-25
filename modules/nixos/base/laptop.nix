{ lib, ... }:

# Per-host battery and backlight, for quickshell.
{
  options.laptop.enable = lib.mkEnableOption "laptop-only shell widgets";
}
