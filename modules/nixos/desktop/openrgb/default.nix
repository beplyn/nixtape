{
  config,
  lib,
  pkgs,
  ...
}:

# OpenRGB server, LEDs always on lighting.json (made in the GUI)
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

  # OpenRGB's own switches: on start, on resume, when the GUI opens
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

    # the repo's copy beats GUI saves: change it in the GUI, then copy it here
    systemd.services.openrgb.preStart = ''
      install -Dm644 ${./lighting.json} ${state}/profiles/${profile}.json
      cfg=${state}/OpenRGB.json
      [ -s "$cfg" ] || echo '{}' > "$cfg"
      ${lib.getExe pkgs.jq} --argjson pm '${profileManager}' '.ProfileManager = ((.ProfileManager // {}) * $pm)' "$cfg" > "$cfg.new"
      mv "$cfg.new" "$cfg"
    '';

    # again after detection, which the startup switch can beat
    systemd.services.openrgb-profile =
    {
      description = "Load the lighting profile into OpenRGB";
      wantedBy = [ "openrgb.service" ];
      after = [ "openrgb.service" ];
      bindsTo = [ "openrgb.service" ];
      # a server restart resets the LEDs, so reload after it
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

    # GUI in the tray at login, as a client
    systemd.user.services.openrgb-gui =
    {
      description = "OpenRGB GUI in the tray";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig =
      {
        # skip the greeter (home is read-only /var/empty)
        ExecCondition = "${pkgs.coreutils}/bin/test -w %h";
        # only a client; the server holds the colours
        ExecStart = "${lib.getExe cfg.package} --startminimized --nodetect";
        Restart = "on-failure";
      };
    };

    # suspend resets the USB controllers and only detection sets them up again,
    # so restart the server; openrgb-profile follows
    powerManagement.resumeCommands = "${config.systemd.package}/bin/systemctl restart --no-block openrgb.service";
  };
}
