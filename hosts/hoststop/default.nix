{ pkgs, domain, lan, wgKeys, ... }:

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
  # every push to master (docs/rebuild.md)
  rebuild.auto.enable = true;

  # k3s ddns points the apex and *. here; k3s.apps add subdomains
  proxy =
  {
    enable = true;
    inherit domain;
    # split-horizon: adguard sends the LAN here; pods via CoreDNS
    lanSubnets = [ lan.subnet "10.42.0.0/16" "10.43.0.0/16" ];
    # DNS-only: clients come straight here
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
    "renovate"
    "glyph"
    "glyph-demo"
  ];
  k3s.lanAddress = lan.address;
  # Wings, mc-router, Minecraft sync; the Panel is the minecraft app
  pelican.enable = true;
  # daily backup of app state and the cluster
  k3s.backup.enable = true;
  # free Steam games into ASF, every 6 hours
  k3s.asfFree.enable = true;
  # off: images are pinned by digest and Renovate bumps them in git (docs/renovate.md)
  k3s.imageUpdate.enable = false;
  # Beszel and Scrutiny at metrics. and disks.
  monitoring.enable = true;

  # Unbound under AdGuard; the router keeps DHCP (docs/networking.md)
  lanServices.unbound.enable = true;
  # bans attackers from nginx and sshd logs
  crowdsec.enable = true;

  # wg0 server on 51820; hoststop is 10.100.0.1
  wireguard =
  {
    enable = true;
    address = "10.100.0.1/24";
    listenPort = 51820;
    # keys from vars.toml (scripts/wireguard); no key, no peer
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

  # kitty terminfo for ssh; `kitten icat` and `wezterm imgcat`
  environment.systemPackages = [ pkgs.kitty pkgs.kitty.terminfo pkgs.wezterm pkgs.rsync ];

  system.stateVersion = "27.05";
}
