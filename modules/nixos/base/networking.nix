{
  networking.networkmanager.enable = true;
  # NetworkManager (and hoststop's network.nix) own the interfaces, not facter's DHCP
  hardware.facter.detected.dhcp.enable = false;
}
