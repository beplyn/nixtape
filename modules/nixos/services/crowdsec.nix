{
  config,
  lib,
  ...
}:

# CrowdSec bans attackers from nginx and sshd logs in the firewall; LAN, WireGuard and
# pod addresses never (docs/networking.md)
let
  cfg = config.crowdsec;
  # Wings has 8080
  api = "127.0.0.1:8095";
in
{
  options.crowdsec.enable = lib.mkEnableOption "CrowdSec with its firewall bouncer, on nginx's and sshd's logs";

  config = lib.mkIf cfg.enable
  {
    services.crowdsec =
    {
      enable = true;
      autoUpdateService = true;
      extraGroups = [ "systemd-journal" "nginx" ];
      readOnlyPaths = [ "/var/log/nginx" ];
      hub =
      {
        collections =
        [
          "crowdsecurity/linux"
          "crowdsecurity/sshd"
          "crowdsecurity/nginx"
          "crowdsecurity/base-http-scenarios"
          "crowdsecurity/http-cve"
        ];
        # private ranges: LAN, wg0, pods
        parsers = [ "crowdsecurity/whitelists" ];
      };
      settings =
      {
        # no community blocklist: crowdsec-setup reruns its registration every 60 s, and a 429
        # kept it failing under rate limits
        config.api.server.listen_uri = api;
        acquisitions =
        [
          {
            source = "journalctl";
            journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
            labels.type = "syslog";
          }
          {
            filenames = [ "/var/log/nginx/*.log" ];
            labels.type = "nginx";
          }
        ];
      };
    };

    services.crowdsec-firewall-bouncer =
    {
      enable = true;
      registerBouncer.enable = true;
      settings.api_url = "http://${api}";
    };
  };
}
