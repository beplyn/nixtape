{ pkgs, ... }:

# keyring, mounts, Bluetooth, file picker
{
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;

  # gvfs: trash, network; udisks2: drives
  services.gvfs.enable = true;
  services.udisks2.enable = true;

  hardware.bluetooth =
  {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;

  # pairing agent for quickshell; without it devices pair with no audio
  systemd.user.services.bt-agent =
  {
    description = "Bluetooth pairing agent";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "bluetooth.target" ];
    serviceConfig =
    {
      ExecStart = "${pkgs.bluez-tools}/bin/bt-agent --capability=NoInputNoOutput";
      Restart = "on-failure";
    };
  };

  # battery and power profiles for the bar
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # the file chooser portal via Nautilus and the gnome portal
  environment.systemPackages = [ pkgs.nautilus ];
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gnome ];
  # replaces hyprland-portals.conf, so its default is kept
  xdg.portal.config.hyprland =
  {
    default = [ "hyprland" "gtk" ];
    "org.freedesktop.impl.portal.FileChooser" = [ "gnome" ];
  };
}
