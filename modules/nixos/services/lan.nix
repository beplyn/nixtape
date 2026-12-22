{
  config,
  lib,
  lan,
  ...
}:

# the LAN's plumbing beside AdGuard: Unbound as its upstream, chrony for time, its DHCP
# settings (rendered into the adguard manifest), and netboot.xyz over PXE (docs/networking.md)
let
  cfg = config.lanServices;
  prefix = lib.last (lib.splitString "/" lan.subnet);
  # the /24's first three octets; the DHCP range is host numbers in it
  net = lib.concatStringsSep "." (lib.take 3 (lib.splitString "." (lib.head (lib.splitString "/" lan.subnet))));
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

    ntp.enable = lib.mkEnableOption "chrony serving time to the LAN, handed out by DHCP";

    dhcp =
    {
      enable = lib.mkEnableOption "AdGuard's DHCP server for the LAN (the router's goes off)";
      interface = lib.mkOption
      {
        type = lib.types.str;
        default = lib.head (wired.unix_device_names or [ "" ]);
        defaultText = lib.literalMD "facter's first Ethernet interface";
        description = "The NIC AdGuard serves DHCP on.";
      };
      range = lib.mkOption
      {
        type = lib.types.listOf lib.types.ints.u8;
        default = lan.dhcp_range or [ 50 150 ];
        description = "First and last host number of the dynamic leases, in lan.subnet's /24.";
      };
      leaseHours = lib.mkOption
      {
        type = lib.types.ints.positive;
        default = 24;
        description = "Lease length; devices keep their address through a short AdGuard restart.";
      };
      # the adguard manifest's dhcp block, as YAML
      yaml = lib.mkOption
      {
        type = lib.types.str;
        readOnly = true;
        internal = true;
        default =
          if !cfg.dhcp.enable then "enabled: false" else ''
            enabled: true
                  interface_name: ${cfg.dhcp.interface}
                  local_domain_name: lan
                  dhcpv4:
                    gateway_ip: ${lan.gateway}
                    subnet_mask: 255.255.255.0
                    range_start: ${net}.${toString (lib.elemAt cfg.dhcp.range 0)}
                    range_end: ${net}.${toString (lib.elemAt cfg.dhcp.range 1)}
                    lease_duration: ${toString (cfg.dhcp.leaseHours * 3600)}
                    icmp_timeout_msec: 1000
                    options: [${lib.optionalString cfg.ntp.enable "\"42 ip ${lan.address}\""}]'';
      };
    };

    netboot.enable = lib.mkEnableOption "netboot.xyz over PXE: Pixiecore answers boot requests beside the DHCP server";
  };

  config = lib.mkMerge
  [
    {
      assertions =
      [
        {
          assertion = !(cfg.dhcp.enable || cfg.ntp.enable || cfg.netboot.enable) || (lan.address != "" && prefix == "24");
          message = "lanServices need lan.address, lan.gateway and a /24 lan.subnet in vars/vars.toml";
        }
        {
          assertion = !cfg.dhcp.enable || (cfg.dhcp.interface != "" && lib.length cfg.dhcp.range == 2
            && lib.elemAt cfg.dhcp.range 0 < lib.elemAt cfg.dhcp.range 1);
          message = "lanServices.dhcp needs an interface and a [first last] range";
        }
        {
          assertion = !cfg.dhcp.enable || lib.elem "adguard" config.k3s.apps;
          message = "lanServices.dhcp is AdGuard's DHCP server: add adguard to k3s.apps";
        }
      ];
    }

    (lib.mkIf cfg.unbound.enable
    {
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
          prefetch = true;
          serve-expired = true;
        };
      };
    })

    (lib.mkIf cfg.ntp.enable
    {
      # replaces timesyncd
      services.chrony =
      {
        enable = true;
        extraConfig = "allow ${lan.subnet}";
      };
      networking.firewall.allowedUDPPorts = [ 123 ];
    })

    (lib.mkIf cfg.netboot.enable
    {
      services.pixiecore =
      {
        enable = true;
        mode = "quick";
        quick = "xyz";
        # proxyDHCP: AdGuard holds port 67, Pixiecore only adds the boot answer
        dhcpNoBind = true;
        # nginx has 80
        port = 8079;
        statusPort = 8079;
        openFirewall = true;
      };
    })
  ];
}
