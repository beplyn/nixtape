{ lib, lan, ... }:

# its address, gateway and subnet: [lan] in vars/vars.toml (docs/vars.md)
let
  inherit (lan) address subnet gateway;
  prefix = lib.last (lib.splitString "/" subnet);
in
{
  assertions =
  [
    {
      assertion = address != "" && gateway != "" && lib.hasInfix "/" subnet;
      message = "hoststop needs lan.address, lan.gateway and lan.subnet (CIDR): fill them in under [lan] in vars/vars.toml";
    }
  ];

  # resolvconf lists only 127.0.0.1 once it's there; keep the router after it, for DNS while AdGuard is down
  networking.resolvconf.extraConfig = "resolv_conf_local_only=NO";

  # static ip; no interface-name so it binds to whichever wired NIC is present
  networking.networkmanager.ensureProfiles.profiles.wired =
  {
    connection =
    {
      id = "wired";
      type = "ethernet";
      autoconnect-priority = 100;
    };
    ipv4 =
    {
      method = "manual";
      address1 = "${address}/${prefix},${gateway}";
      # its own AdGuard first, for the LAN answers to its names (git. for auto-rebuild); the router
      # when AdGuard is down
      dns = "127.0.0.1;${gateway};";
    };
    ipv6.method = "auto";
  };
}
