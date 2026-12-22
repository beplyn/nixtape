{
  config,
  lib,
  ...
}:

# CrowdSec reads nginx's and sshd's logs and bans attackers in the firewall; the community
# blocklist comes along. LAN, WireGuard and pod addresses are never banned (docs/networking.md)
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
        config.api.server =
        {
          listen_uri = api;
          # registers once, for the community blocklist
          online_client.credentials_path = "/var/lib/crowdsec/online_api_credentials.yaml";
        };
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
