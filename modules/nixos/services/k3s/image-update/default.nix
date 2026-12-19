{
  config,
  lib,
  pkgs,
  ...
}:

# daily, pull each app's image tag again and restart the apps it moved, for their security fixes
let
  cfg = config.k3s.imageUpdate;
in
{
  options.k3s.imageUpdate.enable = lib.mkEnableOption "daily updates of the k3s apps' images within their pinned major";

  config = lib.mkIf (config.k3s.enable && cfg.enable)
  {
    systemd.services.k3s-image-update =
    {
      description = "Update the k3s apps' images";
      wants = [ "k3s.service" ];
      after = [ "k3s.service" ];
      unitConfig.OnFailure = config.k3s.onFailure;
      # k3s provides kubectl and crictl
      path = [ config.services.k3s.package pkgs.coreutils pkgs.gawk pkgs.gnugrep pkgs.jq ];
      environment.KUBECONFIG = "/etc/rancher/k3s/k3s.yaml";
      serviceConfig =
      {
        Type = "oneshot";
        Nice = 10;
        TimeoutStartSec = "2h";
        ExecStart = "${pkgs.bash}/bin/bash ${./update.sh}";
      };
    };

    # before the 03:30 backup; Persistent runs a missed one after boot
    systemd.timers.k3s-image-update =
    {
      wantedBy = [ "timers.target" ];
      timerConfig =
      {
        OnCalendar = "*-*-* 03:00:00";
        Persistent = true;
      };
    };
  };
}
