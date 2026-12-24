{
  config,
  lib,
  ...
}:

# Unbound as AdGuard's upstream, so lookups go to the authoritative servers instead of
# Cloudflare and Quad9 (docs/networking.md); the router keeps DHCP and time
let
  cfg = config.lanServices;
  # facter's first wired NIC, as network.nix pins none
  wired = lib.findFirst (n: (n.sub_class.name or "") == "Ethernet") { } (config.hardware.facter.report.hardware.network_interface or [ ]);
in
{
  options.lanServices =
  {
    unbound =
    {
      enable = lib.mkEnableOption "Unbound, a recursive resolver on loopback that AdGuard asks instead of Cloudflare and Quad9";
      port = lib.mkOption
      {
        type = lib.types.port;
        default = 5335;
        description = "Loopback port Unbound answers on.";
      };
    };

    interface = lib.mkOption
    {
      type = lib.types.str;
      default = lib.head (wired.unix_device_names or [ "" ]);
      defaultText = lib.literalMD "facter's first Ethernet interface";
      description = "The LAN NIC, for the apps that scan the LAN (NetAlertX).";
    };
  };

  config = lib.mkIf cfg.unbound.enable
  {
    assertions =
    [
      {
        assertion = lib.elem "adguard" config.k3s.apps;
        message = "lanServices.unbound is AdGuard's upstream: add adguard to k3s.apps";
      }
    ];

    services.unbound =
    {
      enable = true;
      # AdGuard is the resolver everything uses; this is only its upstream
      resolveLocalQueries = false;
      settings.server =
      {
        interface = [ "127.0.0.1" ];
        inherit (cfg.unbound) port;
        access-control = [ "127.0.0.0/8 allow" ];
        # popular entries (and DNSSEC keys) refreshed before they expire
        prefetch = true;
        prefetch-key = true;
        # a day of stale answers when the authoritative servers don't answer
        serve-expired = true;
        serve-expired-ttl = 86400;
        msg-cache-size = "64m";
        rrset-cache-size = "128m";
      };
    };
  };
}
