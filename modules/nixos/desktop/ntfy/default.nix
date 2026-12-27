{
  config,
  lib,
  pkgs,
  domain,
  username,
  ...
}:

# ntfy topic to desktop notifications (docs/apps.md)
let
  cfg = config.ntfy;
  tokenFile = "/var/secrets/ntfy/desktop.token";

  ntfy-desktop = pkgs.writeShellApplication
  {
    name = "ntfy-desktop";
    runtimeInputs = [ pkgs.ntfy-sh pkgs.libnotify pkgs.coreutils pkgs.gnused pkgs.bash ];
    text = builtins.readFile ./ntfy-desktop.sh;
  };
in
{
  options.ntfy =
  {
    enable = lib.mkEnableOption "desktop notifications for an ntfy topic";

    url = lib.mkOption
    {
      type = lib.types.str;
      default = "https://ntfy.${domain}/alerts";
      defaultText = lib.literalExpression ''"https://ntfy.''${domain}/alerts"'';
      description = "Server and topic to subscribe to.";
    };
  };

  config = lib.mkIf cfg.enable
  {
    # a system service: the token is root-only, and the user manager can't load it
    systemd.services.ntfy-desktop =
    {
      description = "Show ntfy messages as desktop notifications";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.ConditionPathExists = tokenFile;
      serviceConfig =
      {
        User = username;
        LoadCredential = "token:${tokenFile}";
        StateDirectory = "ntfy-desktop";
        ExecStart = "${lib.getExe ntfy-desktop} ${cfg.url}";
        Restart = "always";
        RestartSec = 30;
        PrivateTmp = true;
        NoNewPrivileges = true;
      };
    };

    rebuild.secrets.${tokenFile} =
    {
      description = "ntfy token of the desktop user (DESKTOP_TOKEN on hoststop, docs/apps.md)";
      restart = [ "ntfy-desktop.service" ];
    };
  };
}
