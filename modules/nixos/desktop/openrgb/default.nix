{
  config,
  lib,
  pkgs,
  ...
}:

# OpenRGB server, the LEDs always on the lighting profile (lighting.json, made in the GUI)
let
  cfg = config.services.hardware.openrgb;
  profile = "lighting";
  state = "/var/lib/OpenRGB";

  openrgb-profile = pkgs.writeShellApplication
  {
    name = "openrgb-profile";
    runtimeInputs = [ cfg.package pkgs.coreutils pkgs.gnugrep ];
    text = builtins.readFile ./openrgb-profile.sh;
  };

  # OpenRGB's own switches for it: on service start, on resume, when the GUI opens
  profileManager = builtins.toJSON (lib.genAttrs
    [ "service_startup_profile" "resume_profile" "open_profile" ]
    (_: { enabled = true; name = profile; }));
in
{
  options.openrgb.enable = lib.mkEnableOption "OpenRGB with the LEDs on the lighting profile";

  config = lib.mkIf config.openrgb.enable
  {
    services.hardware.openrgb =
    {
      enable = true;
      motherboard = lib.mkDefault "amd";
    };

    environment.systemPackages = [ openrgb-profile ];

    # the repo's copy wins over a GUI save: change it in the GUI, then copy it back here
    systemd.services.openrgb.preStart = ''
      install -Dm644 ${./lighting.json} ${state}/profiles/${profile}.json
      cfg=${state}/OpenRGB.json
      [ -s "$cfg" ] || echo '{}' > "$cfg"
      ${lib.getExe pkgs.jq} --argjson pm '${profileManager}' '.ProfileManager = ((.ProfileManager // {}) * $pm)' "$cfg" > "$cfg.new"
      mv "$cfg.new" "$cfg"
    '';

    # and again once detection is done, which the startup switch can beat
    systemd.services.openrgb-profile =
    {
      description = "Load the lighting profile into OpenRGB";
      wantedBy = [ "openrgb.service" ];
      after = [ "openrgb.service" ];
      bindsTo = [ "openrgb.service" ];
      # a server restart resets the LEDs, so reload after it too
      partOf = [ "openrgb.service" ];
      restartTriggers = [ ./lighting.json ];
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe openrgb-profile} ${profile}";
        DynamicUser = true;
        # OpenRGB keeps a config dir in $HOME
        StateDirectory = "openrgb-profile";
        Environment = "HOME=%S/openrgb-profile";
      };
    };

    # the GUI in the tray at login, a client of the server
    systemd.user.services.openrgb-gui =
    {
      description = "OpenRGB GUI in the tray";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig =
      {
        # skip the greeter, whose home is read-only /var/empty
        ExecCondition = "${pkgs.coreutils}/bin/test -w %h";
        # only a client of the server, which holds the colours
        ExecStart = "${lib.getExe cfg.package} --startminimized --nodetect";
        Restart = "on-failure";
      };
    };

    # some controllers forget their colours over suspend
    powerManagement.resumeCommands = "${config.systemd.package}/bin/systemctl restart --no-block openrgb-profile.service";
  };
}
