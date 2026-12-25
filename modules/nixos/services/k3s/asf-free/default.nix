{
  config,
  lib,
  pkgs,
  ...
}:

# every 6 hours, addlicense the store's 100%-off games via ASF
let
  cfg = config.k3s.asfFree;
in
{
  options.k3s.asfFree.enable = lib.mkEnableOption "claiming free-to-keep Steam games through ASF";

  config = lib.mkIf (config.k3s.enable && cfg.enable)
  {
    systemd.services.asf-free =
    {
      description = "Claim free-to-keep Steam games through ArchiSteamFarm";
      wants = [ "k3s.service" ];
      after = [ "k3s.service" ];
      unitConfig.OnFailure = config.k3s.onFailure;
      path = [ config.services.k3s.package ];
      serviceConfig =
      {
        Type = "oneshot";
        StateDirectory = "asf-free";
        TimeoutStartSec = "30min";
        ExecStart = "${pkgs.python3}/bin/python3 -I ${./free-claim.py}";
      };
    };

    # fixed hours, so rebuild restarts don't shift it; Persistent catches up after boot
    systemd.timers.asf-free =
    {
      wantedBy = [ "timers.target" ];
      timerConfig =
      {
        OnCalendar = "*-*-* 00,06,12,18:20:00";
        RandomizedDelaySec = "5min";
        Persistent = true;
      };
    };
  };
}
