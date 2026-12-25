{ config, lib, ... }:

{
  # off: no claude-code, MS fonts or Steam
  options.unfree.enable = lib.mkOption
  {
    type = lib.types.bool;
    default = true;
    description = "Unfree packages from nixpkgs.";
  };

  config.nixpkgs.config.allowUnfree = config.unfree.enable;
}
