{ pkgs, ... }:

# brightness on external monitors: i2c-dev, and ddcutil's udev rule for the seat user
{
  boot.kernelModules = [ "i2c-dev" ];
  services.udev.packages = [ pkgs.ddcutil ];
}
