# Glance's app tiles by group; apps.nix makes each group a monitor widget. Hosted apps
# without a tile show under "New" on Home.
# tile: title, icon, check (path on the Service; svc/port when they differ),
#   public: check https://<host> instead, altStatus: extra codes that count as up
# url: for non-app tiles, a function of apps.nix' vars
{
  # also in their groups
  pinned = [ "vaultwarden" "miniflux" "paperless" "jellyfin" "forgejo" "immich" ];

  groups =
  [
    { page = "Media"; title = "Watch & Listen"; tiles = [ "jellyfin" "jellyfin-vue" "navidrome" "audiobookshelf" "komga" "jellystat" ]; }
    { page = "Media"; title = "Requests & Downloads"; tiles = [ "seerr" "qbittorrent" "prowlarr" "sonarr" "radarr" "lidarr" "bazarr" "metube" ]; }
    { page = "Life"; title = "Tracking"; tiles = [ "dawarich" "airtrail" "endurain" "koito" "wakapi" ]; }
    { page = "Life"; title = "Planning"; tiles = [ "vikunja" "actual" "mealie" "silverbullet" "radicale" "homebox" ]; }
    { page = "Life"; title = "Home"; tiles = [ "home-assistant" "frigate" ]; }
    { page = "Files"; title = "Files & Documents"; tiles = [ "immich" "ocis" "paperless" "filebrowser" ]; }
    { page = "Files"; title = "Reading & Web"; tiles = [ "miniflux" "linkding" "searxng" "changedetection" ]; }
    { page = "Files"; title = "Tools"; tiles = [ "it-tools" "stirling-pdf" "convertx" "recolor" "excalidraw" "wastebin" "chhoto" ]; }
    { page = "Files"; title = "Games"; tiles = [ "minecraft" "asf" ]; }
    { page = "System"; title = "Identity & Network"; tiles = [ "pocket-id" "tinyauth" "vaultwarden" "adguard" "netalertx" "upsnap" ]; }
    { page = "System"; title = "Dev"; tiles = [ "forgejo" "n8n" "atuin" "headlamp" ]; }
    { page = "System"; title = "Monitoring"; tiles = [ "gatus" "beszel" "scrutiny" "dozzle" "ntfy" "speedtest-tracker" "umami" "goatcounter" "glyph" "glyph-demo" ]; }
  ];

  tiles =
  {
    # Media
    jellyfin = { title = "Jellyfin"; check = "/health"; icon = "di:jellyfin"; };
    jellyfin-vue = { title = "Jellyfin Vue"; icon = "di:jellyfin"; };
    navidrome = { title = "Navidrome"; check = "/ping"; icon = "di:navidrome"; };
    audiobookshelf = { title = "Audiobookshelf"; check = "/healthcheck"; icon = "di:audiobookshelf"; };
    komga = { title = "Komga"; check = "/actuator/health"; icon = "di:komga"; };
    jellystat = { title = "Jellystat"; icon = "mdi:chart-bar"; };
    seerr = { title = "Seerr"; check = "/api/v1/status"; icon = "di:jellyseerr"; };
    qbittorrent = { title = "qBittorrent"; check = "/api/v2/app/version"; icon = "di:qbittorrent"; };
    prowlarr = { title = "Prowlarr"; check = "/ping"; icon = "di:prowlarr"; };
    sonarr = { title = "Sonarr"; check = "/ping"; icon = "di:sonarr"; };
    radarr = { title = "Radarr"; check = "/ping"; icon = "di:radarr"; };
    lidarr = { title = "Lidarr"; check = "/ping"; icon = "di:lidarr"; };
    bazarr = { title = "Bazarr"; icon = "di:bazarr"; };
    metube = { title = "MeTube"; icon = "di:metube"; };

    # Life
    # plain http gets force_ssl's redirect to an https the cluster doesn't serve
    dawarich = { title = "Dawarich"; check = "/api/v1/health"; public = true; icon = "mdi:map-marker-path"; };
    airtrail = { title = "AirTrail"; check = "/api/ping"; icon = "mdi:airplane"; };
    endurain = { title = "Endurain"; check = "/api/v1/about"; icon = "mdi:run"; };
    koito = { title = "Koito"; check = "/apis/web/v1/health"; icon = "mdi:music-circle-outline"; };
    wakapi = { title = "Wakapi"; check = "/api/health"; icon = "mdi:timer-outline"; };
    vikunja = { title = "Vikunja"; check = "/api/v1/info"; icon = "di:vikunja"; };
    actual = { title = "Actual"; check = "/health"; icon = "di:actual-budget"; };
    mealie = { title = "Mealie"; check = "/api/app/about"; icon = "di:mealie"; };
    silverbullet = { title = "SilverBullet"; icon = "di:silverbullet.png"; };
    radicale = { title = "Radicale"; icon = "di:radicale"; };
    homebox = { title = "Homebox"; check = "/api/v1/status"; icon = "mdi:package-variant-closed"; };
    home-assistant = { title = "Home Assistant"; check = "/manifest.json"; icon = "di:home-assistant"; };
    frigate = { title = "Frigate"; check = "/api/version"; icon = "di:frigate"; };

    # Files
    immich = { title = "Immich"; svc = "immich-server"; check = "/api/server/ping"; icon = "di:immich"; };
    ocis = { title = "ownCloud"; check = "/healthz"; icon = "di:owncloud"; };
    # Django answers only its own Host, which glance can't send in-cluster
    paperless = { title = "Paperless"; public = true; icon = "di:paperless-ngx"; };
    filebrowser = { title = "FileBrowser"; check = "/health"; icon = "di:filebrowser"; };
    miniflux = { title = "Miniflux"; check = "/healthcheck"; icon = "di:miniflux-light"; };
    linkding = { title = "Linkding"; check = "/health"; icon = "di:linkding"; };
    searxng = { title = "SearXNG"; check = "/healthz"; icon = "di:searxng"; };
    changedetection = { title = "changedetection.io"; icon = "di:changedetection"; };
    it-tools = { title = "IT-Tools"; icon = "di:it-tools"; };
    stirling-pdf = { title = "Stirling-PDF"; icon = "di:stirling-pdf"; };
    convertx = { title = "ConvertX"; icon = "mdi:file-swap-outline"; };
    recolor = { title = "Recolor"; icon = "mdi:palette-swatch-outline"; };
    excalidraw = { title = "Excalidraw"; icon = "di:excalidraw"; };
    wastebin = { title = "wastebin"; icon = "mdi:trash-can-outline"; };
    chhoto = { title = "Chhoto URL"; icon = "mdi:link-variant"; };
    minecraft = { title = "Pelican Panel"; svc = "pelican"; icon = "mdi:minecraft"; };
    asf = { title = "ArchiSteamFarm"; icon = "mdi:steam"; };

    # System
    # healthz returns 204, which glance flags otherwise
    pocket-id = { title = "Pocket ID"; check = "/healthz"; altStatus = [ 204 ]; icon = "di:pocket-id"; };
    # near-black svg: invert on dark themes
    tinyauth = { title = "Tinyauth"; check = "/api/healthz"; icon = "auto-invert https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons@main/svg/tinyauth.svg"; };
    vaultwarden = { title = "Vaultwarden"; check = "/alive"; icon = "di:vaultwarden-light"; };
    # Service on 3000, not 80
    adguard = { title = "AdGuard Home"; port = 3000; icon = "di:adguard-home"; };
    netalertx = { title = "NetAlertX"; icon = "di:netalertx"; };
    upsnap = { title = "UpSnap"; check = "/api/health"; icon = "di:upsnap"; };
    forgejo = { title = "Forgejo"; check = "/api/healthz"; icon = "di:forgejo"; };
    n8n = { title = "n8n"; check = "/healthz"; icon = "di:n8n"; };
    atuin = { title = "Atuin"; icon = "di:atuin"; };
    headlamp = { title = "Headlamp"; icon = "di:headlamp"; };
    gatus = { title = "Status"; check = "/health"; icon = "di:gatus"; };
    # host services, not apps
    beszel = { title = "Beszel"; url = v: "https://${v."metrics.host"}"; icon = "di:beszel"; };
    scrutiny = { title = "Scrutiny"; url = v: "https://${v."disks.host"}"; icon = "di:scrutiny"; };
    dozzle = { title = "Dozzle"; check = "/healthcheck"; icon = "di:dozzle"; };
    ntfy = { title = "ntfy"; check = "/v1/health"; icon = "di:ntfy"; };
    speedtest-tracker = { title = "Speedtest Tracker"; icon = "mdi:speedometer"; };
    umami = { title = "Umami"; check = "/api/heartbeat"; icon = "mdi:chart-line"; };
    goatcounter = { title = "GoatCounter"; check = "/status"; public = true; icon = "mdi:chart-line"; };
    glyph = { title = "Glyph"; check = "/healthz"; icon = "di:discord"; };
    glyph-demo = { title = "Glyph demo"; check = "/healthz"; icon = "di:discord"; };
  };
}
