{ config, pkgs, domain, lan, wgKeys, ... }:

{
  imports =
  [
    ./hardware.nix
    ./network.nix
    ./storage.nix
  ];

  networking.hostName = "hoststop";
  docker.enable = true;
  encryption.enable = false;
  services.openssh.enable = true;
  # every push to master, see docs/rebuild.md
  rebuild.auto.enable = true;
  # runs the ISO release (.forgejo/workflows/iso.yml); the UUID comes from Forgejo (docs/iso.md)
  forgejoRunner =
  {
    enable = true;
    uuid = "c86bb857-93de-4bee-81f3-d279c63301cf";
  };

  # the k3s ddns keeps the apex and *. pointed here; k3s.apps add their subdomains
  proxy =
  {
    enable = true;
    inherit domain;
    # split-horizon: adguard sends the LAN here; k3s pods arrive via CoreDNS
    lanSubnets = [ lan.subnet "10.42.0.0/16" "10.43.0.0/16" ];
    # DNS-only records: clients come straight here, not through Cloudflare
    cloudflareOnly = false;
  };

  k3s.enable = true;
  k3s.ddns.enable = true;
  k3s.apps =
  [
    "vaultwarden"
    "forgejo"
    "gatus"
    "glance"
    "pocket-id"
    "tinyauth"
    "adguard"
    "ntfy"
    "miniflux"
    "paperless"
    "jellyfin"
    "jellyfin-vue"
    "immich"
    "silverbullet"
    "linkding"
    "chhoto"
    "audiobookshelf"
    "stirling-pdf"
    "filebrowser"
    "actual"
    "wastebin"
    "searxng"
    "vikunja"
    "ocis"
    "radicale"
    "navidrome"
    "metube"
    "qbittorrent"
    "n8n"
    "atuin"
    "changedetection"
    "mealie"
    "excalidraw"
    "minecraft"
    "asf"
    "home-assistant"
    "komga"
    "it-tools"
    "dozzle"
    "prowlarr"
    "sonarr"
    "radarr"
    "bazarr"
    "seerr"
    "homebox"
    "speedtest-tracker"
    "umami"
    "mosquitto"
    "jellystat"
    "lidarr"
    "frigate"
    "convertx"
    "recolor"
    "dawarich"
    "airtrail"
    "wakapi"
    "endurain"
    "koito"
    "goatcounter"
    "headlamp"
    "netalertx"
    "upsnap"
  ];
  k3s.lanAddress = lan.address;
  # Wings, mc-router and the Minecraft sync; the Panel itself is the minecraft app
  pelican.enable = true;
  # app state and the cluster to the backup disk, daily
  k3s.backup.enable = true;
  # free-to-keep Steam games into ASF, every 6 hours
  k3s.asfFree.enable = true;
  # each app's image tag pulled again at 03:00, the apps it moved restarted (docs/apps.md)
  k3s.imageUpdate.enable = true;
  # Beszel and Scrutiny on the host, at metrics. and disks.
  monitoring.enable = true;

  # the LAN's DHCP (AdGuard, range in vars.toml), Unbound under AdGuard, chrony, netboot.xyz (docs/networking.md)
  lanServices =
  {
    dhcp.enable = true;
    unbound.enable = true;
    ntp.enable = true;
    netboot.enable = true;
  };
  # bans attackers seen in nginx's and sshd's logs
  crowdsec.enable = true;
  # daily encrypted copy off the machine; rebuild asks for the repository (docs/backups.md)
  offsite =
  {
    enable = true;
    paths =
    [
      config.k3s.backup.target
      "${config.k3s.storage.bulk}/photos"
      "${config.k3s.storage.bulk}/documents"
      "${config.k3s.storage.bulk}/notes"
      "${config.k3s.storage.bulk}/sync"
    ];
  };

  # wg0 server: desktops dial in on 51820, ssh to hoststop at 10.100.0.1
  wireguard =
  {
    enable = true;
    address = "10.100.0.1/24";
    listenPort = 51820;
    # keys come from vars.toml (scripts/wireguard); no key, no peer
    peers =
    [
      {
        # chonktop
        publicKey = wgKeys.chonktop or "";
        allowedIPs = [ "10.100.0.2/32" ];
      }
      {
        # larptop
        publicKey = wgKeys.larptop or "";
        allowedIPs = [ "10.100.0.3/32" ];
      }
    ];
  };

  # kitty's terminfo for ssh, and both image CLIs: `kitten icat` (kitty protocol), `wezterm imgcat` (iTerm2 protocol)
  environment.systemPackages = [ pkgs.kitty pkgs.kitty.terminfo pkgs.wezterm pkgs.rsync ];

  system.stateVersion = "27.05";
}
