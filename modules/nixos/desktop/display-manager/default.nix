# SDDM on Wayland into Hyprland, in the shell's look
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:

let
  p = config.themes.palette;
  # sddm's weston defaults, with the host's keyboard
  westonIni = pkgs.writeText "weston.ini" ''
    [keyboard]
    keymap_layout=${config.services.xserver.xkb.layout}

    [libinput]
    enable-tap=true
  '';

  # #AARRGGBB: alpha in front
  withAlpha = alpha: colour: "#${alpha}${lib.removePrefix "#" colour}";

  # accent is the palette's primary (lib/themes.nix, shared with the shell)
  themeQml = pkgs.writeText "Theme.qml" ''
    import QtQuick 2.15

    // generated from the Stylix palette, see modules/nixos/desktop/display-manager/default.nix
    QtObject
    {
        readonly property color background: "${p.background}"
        readonly property color mantle: "${p.mantle}"
        readonly property color surface: "${p.surface}"
        readonly property color subtext: "${p.subtext}"
        readonly property color foreground: "${p.foreground}"
        readonly property color bright: "${p.bright}"
        readonly property int radius: ${toString config.themes.shell.radius}
        readonly property int innerRadius: ${toString config.themes.shell.innerRadius}
        readonly property color muted: "${p.muted}"
        readonly property color red: "${p.red}"
        readonly property color yellow: "${p.warning}"
        readonly property color primary: "${p.primary}"
        readonly property color scrimTop: "${withAlpha "59" p.background}"
        readonly property color scrimBottom: "${withAlpha "e6" p.background}"
        readonly property color card: "${withAlpha "d9" p.mantle}"
        readonly property color hover: "${withAlpha "24" p.primary}"
        readonly property string sans: "${config.stylix.fonts.sansSerif.name}"
        readonly property string mono: "${config.stylix.fonts.monospace.name}"
    }
  '';
  # themes live in share/sddm/themes; the background is the boot wallpaper
  theme = pkgs.runCommand "sddm-theme-rice" { } ''
    dir=$out/share/sddm/themes/rice
    mkdir -p $dir
    cp ${./sddm-theme/Main.qml} $dir/Main.qml
    cp ${inputs.bootwall}/boot.png $dir/background.png
    cp ${themeQml} $dir/Theme.qml
    cp ${./sddm-theme/metadata.desktop} $dir/metadata.desktop
    cp ${./sddm-theme/theme.conf} $dir/theme.conf
  '';
  # `sddm-preview`: the greeter in a window, to check changes without logging out. This
  # copy of the theme only prints its power calls, so a preview never suspends or shuts
  # down (test mode alone doesn't guarantee that).
  previewTheme = pkgs.runCommand "sddm-theme-rice-preview" { }
  ''
    mkdir -p $out/share/sddm/themes/rice
    cp ${theme}/share/sddm/themes/rice/* $out/share/sddm/themes/rice/
    chmod -R u+w $out
    sed -i \
      -e 's/sddm\.suspend();/console.log("preview: suspend (not run)");/' \
      -e 's/sddm\.reboot();/console.log("preview: reboot (not run)");/' \
      -e 's/sddm\.powerOff();/console.log("preview: shut down (not run)");/' \
      $out/share/sddm/themes/rice/Main.qml
  '';

  preview = pkgs.writeShellApplication
  {
    name = "sddm-preview";
    text = ''
      export QT_QPA_PLATFORM="''${QT_QPA_PLATFORM:-wayland}"
      exec ${config.services.displayManager.sddm.package}/bin/sddm-greeter-qt6 --test-mode --theme ${previewTheme}/share/sddm/themes/rice "$@"
    '';
  };
in
{
  # the greeter's cursor theme must be installed system-wide
  environment.systemPackages = [ theme preview config.stylix.cursor.package ];

  # weston reads the cursor from its environment, not sddm's config
  systemd.services.display-manager.environment =
  {
    XCURSOR_THEME = config.stylix.cursor.name;
    XCURSOR_SIZE = toString config.stylix.cursor.size;
    XCURSOR_PATH = "${config.stylix.cursor.package}/share/icons";
  };

  services.displayManager =
  {
    sddm =
    {
      enable = true;
      wayland.enable = true;
      theme = "rice";
      settings =
      {
        Theme =
        {
          CursorTheme = config.stylix.cursor.name;
          CursorSize = config.stylix.cursor.size;
        };
        # the greeter draws its own cursor from its environment
        General.GreeterEnvironment = lib.concatStringsSep "," [
          "XCURSOR_THEME=${config.stylix.cursor.name}"
          "XCURSOR_SIZE=${toString config.stylix.cursor.size}"
          "XCURSOR_PATH=${config.stylix.cursor.package}/share/icons"
        ];
      };
      # set on weston's command line: sddm's helper doesn't pass the env on
      wayland.compositorCommand = lib.concatStringsSep " " [
        "${pkgs.coreutils}/bin/env"
        "XCURSOR_THEME=${config.stylix.cursor.name}"
        "XCURSOR_SIZE=${toString config.stylix.cursor.size}"
        "XCURSOR_PATH=${config.stylix.cursor.package}/share/icons"
        "${pkgs.weston}/bin/weston --shell=kiosk -c ${westonIni}"
      ];
    };
    defaultSession = "hyprland";
  };
}
