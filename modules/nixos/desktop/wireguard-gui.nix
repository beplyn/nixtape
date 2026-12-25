{ pkgs, ... }:

# GUI for the wg0 NetworkManager profile: the toggle is in the control center,
# nm-connection-editor edits it
{
  environment.systemPackages = [ pkgs.networkmanagerapplet ];
}
