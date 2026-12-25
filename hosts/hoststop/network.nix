{ lib, lan, ... }:

# address, gateway, subnet: [lan] in vars/vars.toml (docs/vars.md)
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

  # resolvconf keeps only 127.0.0.1; the router after it covers AdGuard being down
  networking.resolvconf.extraConfig = "resolv_conf_local_only=NO";

  # static ip on whichever wired NIC is present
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
      # its own AdGuard first, for LAN names (git. for auto-rebuild); the router when it's down
      dns = "127.0.0.1;${gateway};";
    };
    ipv6.method = "auto";
  };
}
