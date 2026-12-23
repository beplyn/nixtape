{
  config,
  lib,
  ...
}:

# CrowdSec reads nginx's and sshd's logs and bans attackers in the firewall. LAN, WireGuard
# and pod addresses are never banned (docs/networking.md)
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
        # private ranges: the LAN, wg0 and the pods
        parsers = [ "crowdsecurity/whitelists" ];
      };
      settings =
      {
        # no community blocklist: its registration runs in crowdsec-setup, which the engine reruns
        # every 60 s, and a failed one (429) kept it failing and the API rate-limiting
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
