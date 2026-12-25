{ lib, pkgs, ... }:

# config is dotfiles/hyprland, stowed into ~. The module brings the portal (xdph),
# polkit and the session file.
{
  programs.hyprland =
  {
    enable = true;
    xwayland.enable = true;
  };

  # hide hyprland-uwsm.desktop; hyprland.lua runs the session
  environment.sessionVariables.XDG_DATA_DIRS = lib.mkBefore
  [
    "${pkgs.writeTextDir "share/wayland-sessions/hyprland-uwsm.desktop" ''
      [Desktop Entry]
      Name=Hyprland (uwsm-managed)
      Type=Application
      Hidden=true
    ''}/share"
  ];

  # other hypr tools; daemons are user units (dotfiles/services)
  environment.systemPackages =
  [
    pkgs.hyprpicker
    # OCR picker (Super+Shift+t)
    (pkgs.tesseract.override { enableLanguages = [ "eng" "hun" ]; })
    pkgs.hyprsysteminfo
    pkgs.hyprpwcenter
    pkgs.hyprshutdown
  ];

  # instant replay (Super+Alt+r saves the last minute); the setcap wrapper captures
  # without a portal prompt
  programs.gpu-screen-recorder.enable = true;

  # portal only: DCC breaks Chromium screen shares on radeonsi
  systemd.user.services.xdg-desktop-portal-hyprland.environment.AMD_DEBUG = "nodcc";

  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  security.pam.services.hyprlock = { };
}
