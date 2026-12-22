{
  config,
  lib,
  pkgs,
  subst,
  username,
  email,
  themeName,
  themeTable,
  lan,
  ...
}:

# k3s apps, one manifest each in ./manifests; nginx reaches them on loopback NodePorts
let
  cfg = config.k3s;
  st = cfg.storage;
  # every workload runs as this uid where its image allows it
  uid = 3000;
  alertTopic = "alerts";
  forgejoThemes = import ./forgejo-themes.nix { inherit pkgs themeTable; };
  # forgejo's img/ assets: the NixOS logo in the palette, also as the favicon
  forgejoLogo = pkgs.runCommand "forgejo-logo" { }
  ''
    mkdir $out
    cp ${config.themes.logo}/logo.svg $out/logo.svg
    cp ${config.themes.logo}/logo.png $out/logo.png
    cp ${config.themes.logo}/logo.svg $out/favicon.svg
    cp ${config.themes.logo}/logo.png $out/favicon.png
  '';

  # tmpfiles entries; "v" is a btrfs subvolume (a plain dir elsewhere)
  own = type: mode: user: group: path: "${type} ${path} ${mode} ${user} ${group} -";
  app = own "d" "0750" (toString uid) (toString uid);
  root = own "d" "0700" "root" "root";
  subvol = own "v" "0755" username "users";
  # yours, for the apps that run as you so their files on tank are yours too
  mine = own "d" "0700" username "users";
  # tank dirs both you and the app write, new files staying in the users group
  shared = own "d" "2775" (toString uid) "users";

  # host: subdomain (unset = not proxied)  port: NodePort
  # body: upload limit (Cloudflare: 100m)  timeout: upstream read timeout (Cloudflare: 100s)
  # secrets: generated keys (secrets.sh)   dirs: what the pods mount
  # extra: more manifests                  lan: host ports open to the LAN
  # postgres: what to pg_dumpall           oidc: Pocket ID client (oidc-sync.sh)
  # auth: tinyauth in front                authSkip(Token): paths left to the app's login
  # dnsOnly: unproxied subdomain (ddns)
  # anubis: scraper wall on "/" (default on; false for websockets or app clients)
  # errorPages: cats pages for upstream errors (default on; false when clients parse them)
  # analytics: GoatCounter's script in its HTML pages (default on, with goatcounter enabled)
  # apps with phone or CLI clients skip tinyauth and log in themselves
  apps =
  {
    vaultwarden =
    {
      host = "vault";
      port = 30080;
      body = "100m";
      secrets = [ "ADMIN_TOKEN" ];
      dirs = [ (app "${st.state}/vaultwarden") ];
      oidc.callbacks = [ "/identity/connect/oidc-signin" ];
      # clients need the token endpoint's JSON, also its 400s (bad password, 2fa)
      anubis = false;
      errorPages = false;
    };
    forgejo =
    {
      host = "git";
      port = 30030;
      body = "100m";
      secrets = [ "SECRET_KEY" "INTERNAL_TOKEN" "ADMIN_PASSWORD" ];
      # app.ini lives in data/custom/conf
      dirs =
      [
        (app "${st.state}/forgejo")
        (app "${st.state}/forgejo/data")
      ];
      # git over ssh, LAN only: Cloudflare doesn't proxy it
      lan.tcp = [ 22 ];
      oidc.callbacks = [ "/user/oauth2/pocket-id/callback" ];
    };
    gatus =
    {
      host = "status";
      port = 30081;
      dirs = [ (app "${st.state}/gatus") ];
      auth = true;
    };
    glance =
    {
      host = "home";
      port = 30082;
      auth = true;
    };
    pocket-id =
    {
      host = "id";
      port = 30141;
      # STATIC_API_KEY: oidc-sync's admin login
      secrets = [ "ENCRYPTION_KEY" "STATIC_API_KEY" ];
      dirs = [ (app "${st.state}/pocket-id") ];
      # anubis challenges the token POST, which a JSON API can't pass
      anubis = false;
    };
    # forward auth in front of the auth apps, Pocket ID its only login
    tinyauth =
    {
      host = "auth";
      port = 30300;
      dirs =
      [
        (app "${st.state}/tinyauth")
        (app "${st.state}/tinyauth/oidc")
      ];
      oidc.callbacks = [ "/api/oauth/callback/pocketid" ];
    };
    # LAN DNS with ad and tracker lists; the admin UI sits behind tinyauth
    adguard =
    {
      host = "dns";
      port = 30111;
      secrets = [ "ADMIN_PASSWORD" "ADMIN_HASH=bcrypt:ADMIN_PASSWORD" ];
      dirs = [ (app "${st.state}/adguard") ];
      lan =
      {
        tcp = [ 53 853 ];
        udp = [ 53 853 ] ++ lib.optional config.lanServices.dhcp.enable 67;
      };
      auth = true;
    };
    # admin is you; hoststop is the publish-only user the host's failure alerts use
    ntfy =
    {
      host = "ntfy";
      port = 30083;
      secrets =
      [
        "ADMIN_PASSWORD"
        "ADMIN_HASH=bcrypt:ADMIN_PASSWORD"
        "ALERT_PASSWORD"
        "ALERT_HASH=bcrypt:ALERT_PASSWORD"
        "ALERT_TOKEN=ntfy-token"
      ];
      dirs = [ (app "${st.state}/ntfy") ];
    };
    miniflux =
    {
      host = "rss";
      port = 30084;
      secrets = [ "POSTGRES_PASSWORD" "ADMIN_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/miniflux")
        (app "${st.state}/miniflux/postgres")
      ];
      postgres =
      {
        deployment = "miniflux-db";
        user = "miniflux";
      };
      oidc.callbacks = [ "/oauth2/oidc/callback" ];
    };
    paperless =
    {
      host = "docs";
      port = 30085;
      body = "100m";
      secrets = [ "SECRET_KEY" "ADMIN_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/paperless")
        (subvol "${st.bulk}/documents")
        (app "${st.bulk}/documents/media")
        (app "${st.bulk}/documents/export")
        # drop files in here as ${username}
        (shared "${st.bulk}/documents/consume")
      ];
      oidc.callbacks = [ "/accounts/oidc/pocket-id/login/callback/" ];
    };
    jellyfin =
    {
      host = "media";
      port = 30096;
      body = "20m";
      dirs =
      [
        (app "${st.state}/jellyfin")
        (app "${st.cache}/jellyfin")
        (app "${st.scratch}/jellyfin-transcodes")
        # yours to fill; jellyfin only gets them read-only
        (subvol "${st.bulk}/music")
        (subvol "${st.bulk}/video")
      ];
      # it asks for the GPU, so the plugin comes with it or the pod stays Pending
      extra = [ "intel-gpu" ];
      # anubis can't pass its /socket websocket or jellyfin-vue's cross-origin calls
      anubis = false;
    };
    # upstream runs it as root, so its dirs are root's
    immich =
    {
      host = "photos";
      port = 30283;
      body = "400m";
      secrets = [ "DB_PASSWORD" ];
      oidc.callbacks = [ "/auth/login" "app.immich:///oauth-callback" ];
      dirs =
      [
        (own "v" "0700" "root" "root" "${st.bulk}/photos")
        (root "${st.cache}/immich-thumbs")
        (root "${st.cache}/immich-models")
        (root "${st.scratch}/immich-encoded-video")
        (root "${st.state}/immich")
        # postgres runs as 999 and owns this; root-owned locked it out
        (own "d" "0700" "999" "999" "${st.state}/immich/postgres")
      ];
      postgres =
      {
        deployment = "immich-postgres";
        user = "postgres";
      };
    };
    # plain .md files on tank, edited as ${username}
    silverbullet =
    {
      host = "notes";
      port = 30086;
      body = "100m";
      dirs = [ (subvol "${st.bulk}/notes") ];
      auth = true;
    };
    # its bootstrap and task runner want root and drop to the image's www-data (33)
    linkding =
    {
      host = "links";
      port = 30087;
      secrets = [ "ADMIN_PASSWORD" ];
      dirs = [ (own "d" "0750" "33" "33" "${st.state}/linkding") ];
      oidc.callbacks = [ "/oidc/callback/" ];
      # the browser extension's token calls to /api/ can't pass a challenge
      anubis = false;
    };
    # the phone apps log in themselves, so not behind tinyauth
    audiobookshelf =
    {
      host = "books";
      port = 30088;
      body = "100m";
      # set in its admin UI from audiobookshelf-oidc (docs/pocket-id.md)
      oidc.callbacks = [ "/auth/openid/callback" "audiobookshelf://oauth" ];
      dirs =
      [
        (app "${st.state}/audiobookshelf")
        (app "${st.state}/audiobookshelf/config")
        (app "${st.state}/audiobookshelf/metadata")
        # yours to fill; it only gets it read-only, apart from the podcasts it downloads
        (subvol "${st.bulk}/books")
        (shared "${st.bulk}/books/podcasts")
      ];
    };
    # nothing kept, every file only lives as long as its request
    stirling-pdf =
    {
      host = "pdf";
      port = 30089;
      body = "100m";
      auth = true;
    };
    # all of tank, as ${username}; share links work without a login
    filebrowser =
    {
      host = "files";
      port = 30090;
      body = "100m";
      secrets = [ "ADMIN_PASSWORD" ];
      dirs = [ (mine "${st.state}/filebrowser") ];
      auth = true;
      authSkip =
      [
        "^~ /share/"
        "^~ /api/public/"
        "^~ /static/"
      ];
    };
    actual =
    {
      host = "budget";
      port = 30506;
      body = "20m";
      dirs = [ (app "${st.state}/actual") ];
      oidc.callbacks = [ "/openid/callback" ];
    };
    # public: anyone can make and read pastes, no tinyauth
    wastebin =
    {
      host = "bin";
      port = 30091;
      body = "10m";
      secrets = [ "SIGNING_KEY" "PASSWORD_SALT" ];
      dirs = [ (app "${st.state}/wastebin") ];
    };
    searxng =
    {
      host = "search";
      port = 30092;
      secrets = [ "SECRET_KEY" ];
      auth = true;
    };
    # the phone apps log in themselves
    vikunja =
    {
      host = "tasks";
      port = 30093;
      body = "20m";
      secrets = [ "JWT_SECRET" "ADMIN_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/vikunja")
        (app "${st.state}/vikunja/files")
      ];
      oidc.callbacks = [ "/auth/openid/pocketid" ];
    };
    # ownCloud Infinite Scale (Google Drive replacement); native OIDC, so no tinyauth
    ocis =
    {
      host = "drive";
      port = 30106;
      body = "100m";
      secrets = [ "OCIS_JWT_SECRET" "OCIS_TRANSFER_SECRET" "OCIS_MACHINE_AUTH_API_KEY" "OCIS_SERVICE_ACCOUNT_SECRET" "OCIS_SYSTEM_USER_API_KEY" ];
      dirs = [ (app "${st.state}/ocis") ];
      # the web client; no secret (docs/drive.md)
      oidc = { public = true; callbacks = [ "/" "/oidc-callback.html" "/oidc-silent-redirect.html" ]; };
      # the login's callback page sits under "/", where anubis stalls the code
      anubis = false;
    };
    # CalDAV/CardDAV clients log in with basic auth
    radicale =
    {
      host = "cal";
      port = 30094;
      secrets = [ "ADMIN_PASSWORD" "ADMIN_HASH=bcrypt:ADMIN_PASSWORD" ];
      dirs = [ (app "${st.state}/radicale") ];
    };
    # Subsonic clients log in themselves
    navidrome =
    {
      host = "music";
      port = 30095;
      secrets = [ "ADMIN_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/navidrome")
        # jellyfin's too; it only gets it read-only
        (subvol "${st.bulk}/music")
      ];
      auth = true;
      # subsonic apps log in with navidrome's own password
      authSkip = [ "^~ /rest/" ];
    };
    # webhooks and forms are called by other services, without a login
    n8n =
    {
      host = "flow";
      port = 30097;
      body = "20m";
      secrets = [ "ENCRYPTION_KEY" ];
      dirs = [ (app "${st.state}/n8n") ];
    };
    # the atuin client syncs with its own account
    atuin =
    {
      host = "sh";
      port = 30098;
      body = "20m";
      dirs = [ (app "${st.state}/atuin") ];
    };
    changedetection =
    {
      host = "watch";
      port = 30099;
      dirs = [ (app "${st.state}/changedetection") ];
      auth = true;
    };
    mealie =
    {
      host = "recipes";
      port = 30100;
      body = "20m";
      dirs = [ (app "${st.state}/mealie") ];
      auth = true;
      oidc.callbacks = [ "/login" ];
    };
    # paste a link: audio lands in navidrome's music, video in jellyfin's
    metube =
    {
      host = "dl";
      port = 30102;
      dirs =
      [
        (mine "${st.state}/metube")
        (subvol "${st.bulk}/music")
        (subvol "${st.bulk}/video")
      ];
      auth = true;
    };
    # .torrent or magnet: done lands in jellyfin's video, partial on scratch
    qbittorrent =
    {
      host = "torrent";
      port = 30103;
      body = "20m";
      dirs =
      [
        (mine "${st.state}/qbittorrent")
        (mine "${st.scratch}/qbittorrent")
        (subvol "${st.bulk}/video")
        # general torrent dir, also browsable in filebrowser
        (subvol "${st.bulk}/torrents")
      ];
      lan =
      {
        tcp = [ 6881 ];
        udp = [ 6881 ];
      };
      auth = true;
    };
    # go.<domain>/slug redirects, no login; the admin page is behind CHHOTO_PASSWORD
    chhoto =
    {
      host = "go";
      port = 30105;
      secrets = [ "ADMIN_PASSWORD" ];
      dirs = [ (app "${st.state}/chhoto") ];
    };
    # nothing kept: drawings stay in the browser unless exported
    excalidraw =
    {
      host = "draw";
      port = 30101;
      auth = true;
    };
    # vanilla on 25565; mc. is DNS-only (Cloudflare proxies only HTTP); Java scaled to 0
    minecraft =
    {
      host = "mc";
      port = 30110;
      body = "100m";
      secrets = [ "DB_ROOT_PASSWORD" "DB_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/minecraft")
        # www-data in the panel image
        (own "d" "0750" "82" "82" "${st.state}/minecraft/pelican")
        # mariadb runs as 999
        (own "d" "0700" "999" "999" "${st.state}/minecraft/pelican-db")
      ];
      extra = [ "pelican" ];
      # set in the panel by hand: the client and Secret only
      oidc.callbacks = [ ];
      lan.tcp = [ 25565 ];
      dnsOnly = [ "mc" "*.mc" ];
    };
    # idles games for card drops; no web UI outside the cluster; asf-bot holds the login
    asf =
    {
      dirs = [ (app "${st.state}/asf") ];
    };
    # hostNetwork for LAN device discovery; companion app logs in directly, so no tinyauth
    # HA 400s on X-Forwarded-For from its own host, so nginx doesn't send it; no anubis for the app's websockets
    home-assistant =
    {
      host = "ha";
      port = 30112;
      body = "100m";
      forwardedFor = false;
      anubis = false;
      dirs = [ (root "${st.state}/home-assistant") ];
    };
    # comics, manga and ebooks; native Pocket ID OIDC and OPDS/basic auth for reader apps
    komga =
    {
      host = "comics";
      port = 30113;
      body = "100m";
      dirs =
      [
        (app "${st.state}/komga")
        (subvol "${st.bulk}/comics")
      ];
      oidc.callbacks = [ "/login/oauth2/code/pocket-id" ];
    };
    # stateless developer utilities behind tinyauth
    it-tools =
    {
      host = "tools";
      port = 30114;
      auth = true;
    };
    # live k3s pod logs in k8s mode; tinyauth passes Remote-User/Email
    dozzle =
    {
      host = "logs";
      port = 30115;
      auth = true;
    };
    # cluster web UI; acts as its own ServiceAccount, so tinyauth is its only login
    headlamp =
    {
      host = "kube";
      port = 30165;
      auth = true;
    };
    # LAN devices, new ones alerted; hostNetwork for the ARP scans
    netalertx =
    {
      host = "devices";
      port = 30166;
      dirs = [ (app "${st.state}/netalertx") ];
      auth = true;
    };
    # Wake-on-LAN buttons for the desktops; hostNetwork for the broadcasts
    upsnap =
    {
      host = "wake";
      port = 30167;
      dirs = [ (app "${st.state}/upsnap") ];
      auth = true;
    };
    prowlarr =
    {
      host = "prowlarr";
      port = 30116;
      dirs = [ (mine "${st.state}/prowlarr") ];
      auth = true;
      authSkip = [ "^~ /api/" ];
    };
    # TV & anime: mounts @bulk@/video so downloads hardlinks to /video/series and /video/animes
    sonarr =
    {
      host = "sonarr";
      port = 30117;
      dirs =
      [
        (mine "${st.state}/sonarr")
        (subvol "${st.bulk}/video")
      ];
      auth = true;
      authSkip = [ "^~ /api/" ];
    };
    # movies: mounts @bulk@/video so downloads hardlinks to /video/movies
    radarr =
    {
      host = "radarr";
      port = 30118;
      dirs =
      [
        (mine "${st.state}/radarr")
        (subvol "${st.bulk}/video")
      ];
      auth = true;
      authSkip = [ "^~ /api/" ];
    };
    bazarr =
    {
      host = "bazarr";
      port = 30119;
      dirs =
      [
        (mine "${st.state}/bazarr")
        (subvol "${st.bulk}/video")
      ];
      auth = true;
      authSkip = [ "^~ /api/" ];
    };
    # media requests; users sign in with Jellyfin or Pocket ID
    seerr =
    {
      host = "requests";
      port = 30120;
      dirs = [ (mine "${st.state}/seerr") ];
    };
    # alternative browser frontends for jellyfin; stateless, point them at jellyfin's URL
    jellyfin-vue =
    {
      host = "vue";
      port = 30150;
    };
    # home inventory: belongings, warranties, receipts
    homebox =
    {
      host = "inventory";
      port = 30151;
      secrets = [ "API_KEY_PEPPER" ];
      dirs = [ (app "${st.state}/homebox") ];
      auth = true;
    };
    # Laravel's APP_KEY is generated as base64 (secrets.sh laravel)
    speedtest-tracker =
    {
      host = "speedtest";
      port = 30152;
      secrets = [ "APP_KEY=laravel" ];
      dirs = [ (app "${st.state}/speedtest-tracker") ];
      auth = true;
    };
    # tracking script and collector must stay public, so no tinyauth; the dashboard has its own login
    umami =
    {
      host = "analytics";
      port = 30153;
      secrets = [ "POSTGRES_PASSWORD" "APP_SECRET" ];
      dirs =
      [
        (app "${st.state}/umami")
        (app "${st.state}/umami/postgres")
      ];
      postgres =
      {
        deployment = "umami-db";
        user = "umami";
      };
    };
    # MQTT for LAN devices and Home Assistant on 1883 (password); Frigate uses the cluster-only 1884
    mosquitto =
    {
      secrets = [ "MQTT_PASSWORD" ];
      dirs = [ (app "${st.state}/mosquitto") ];
      lan.tcp = [ 1883 ];
    };
    # Jellyfin watch stats; point it at http://jellyfin.jellyfin.svc
    jellystat =
    {
      host = "jellystat";
      port = 30154;
      secrets = [ "POSTGRES_PASSWORD" "JWT_SECRET" ];
      dirs =
      [
        (app "${st.state}/jellystat")
        (app "${st.state}/jellystat/postgres")
        (app "${st.state}/jellystat/backup")
      ];
      postgres =
      {
        deployment = "jellystat-db";
        user = "jellystat";
      };
      auth = true;
    };
    # music automation: mounts @bulk@/music, the library navidrome and jellyfin read
    lidarr =
    {
      host = "lidarr";
      port = 30155;
      dirs =
      [
        (mine "${st.state}/lidarr")
        (subvol "${st.bulk}/music")
      ];
      auth = true;
      authSkip = [ "^~ /api/" ];
    };
    # NVR: detection on the Arc GPU, recordings on scratch; cameras go in config.yml on the state dir
    frigate =
    {
      host = "nvr";
      port = 30156;
      dirs =
      [
        (app "${st.state}/frigate")
        (app "${st.scratch}/frigate")
      ];
      extra = [ "intel-gpu" ];
      auth = true;
    };
    # Convertio alternative: any-to-any file conversion, accounts in the app
    convertx =
    {
      host = "convert";
      port = 30157;
      body = "100m";
      secrets = [ "JWT_SECRET" ];
      dirs = [ (mine "${st.state}/convertx") ];
      auth = true;
    };
    # location history; phones (OwnTracks, Overland, the Dawarich app) post points with an API key
    dawarich =
    {
      host = "timeline";
      port = 30159;
      # Takeout and GPX imports
      body = "100m";
      secrets =
      [
        "POSTGRES_PASSWORD"
        "SECRET_KEY_BASE"
        "OTP_PRIMARY_KEY"
        "OTP_DETERMINISTIC_KEY"
        "OTP_KEY_DERIVATION_SALT"
      ];
      dirs =
      [
        (app "${st.state}/dawarich")
        (app "${st.state}/dawarich/public")
        (app "${st.state}/dawarich/storage")
        (app "${st.state}/dawarich/watched")
        (app "${st.state}/dawarich/redis")
        (app "${st.state}/dawarich/postgres")
      ];
      postgres =
      {
        deployment = "dawarich-db";
        user = "dawarich";
      };
      oidc.callbacks = [ "/users/auth/openid_connect/callback" ];
      # phone apps post to /api/v1 and can't pass the challenge
      anubis = false;
    };
    # flight log on a world map, imports from Flighty, myFlightradar24 and others
    airtrail =
    {
      host = "flights";
      port = 30160;
      secrets = [ "POSTGRES_PASSWORD" ];
      dirs =
      [
        (app "${st.state}/airtrail")
        (app "${st.state}/airtrail/uploads")
        (app "${st.state}/airtrail/postgres")
      ];
      postgres =
      {
        deployment = "airtrail-db";
        user = "airtrail";
      };
      oidc.callbacks = [ "/login" ];
    };
    # coding time from the WakaTime plugins (docs/wakapi.md); heartbeats post to /api
    wakapi =
    {
      host = "coding";
      port = 30161;
      secrets = [ "POSTGRES_PASSWORD" "PASSWORD_SALT" ];
      dirs =
      [
        (app "${st.state}/wakapi")
        (app "${st.state}/wakapi/postgres")
      ];
      postgres =
      {
        deployment = "wakapi-db";
        user = "wakapi";
      };
      oidc.callbacks = [ "/oidc/pocket-id/callback" ];
      # wakatime-cli can't pass the challenge
      anubis = false;
    };
    # runs, rides and walks on maps; Garmin and Strava sync
    endurain =
    {
      host = "fitness";
      port = 30162;
      # FIT, GPX and bulk ZIP imports
      body = "100m";
      secrets = [ "POSTGRES_PASSWORD" "SECRET_KEY" "FERNET_KEY=fernet" ];
      # set in its admin UI from endurain-oidc (docs/pocket-id.md)
      oidc.callbacks = [ "/api/v1/public/idp/callback/pocket-id" ];
      dirs =
      [
        (app "${st.state}/endurain")
        (app "${st.state}/endurain/data")
        (app "${st.state}/endurain/logs")
        (app "${st.state}/endurain/postgres")
      ];
      postgres =
      {
        deployment = "endurain-db";
        user = "endurain";
      };
      # the phone app and Gadgetbridge use its API
      anubis = false;
    };
    # listening stats; Navidrome scrobbles in-cluster, other scrobblers post to /apis/listenbrainz
    koito =
    {
      host = "fm";
      port = 30163;
      secrets = [ "ADMIN_PASSWORD" ];
      dirs = [ (app "${st.state}/koito") ];
      anubis = false;
    };
    # cookie-free web stats; the counter is hit by every visitor, so no anubis or tinyauth
    goatcounter =
    {
      host = "stats";
      port = 30164;
      dirs = [ (app "${st.state}/goatcounter") ];
      anubis = false;
      # its own pages aren't counted
      analytics = false;
    };
    # lutgen-style palette recolor for photos, GIFs and SVGs
    recolor =
    {
      host = "recolor";
      port = 30158;
      body = "100m";
      auth = true;
    };
  };

  enabled = lib.filterAttrs (n: _: lib.elem n cfg.apps) apps;
  proxied = lib.filterAttrs (_: a: a ? host) enabled;

  fqdn = a: "${a.host}.${config.proxy.domain}";
  # callbacks are paths on the app's host unless they name a scheme
  oidcSpec = pkgs.writeText "k3s-oidc-sync.json" (builtins.toJSON
  {
    admin = username;
    # tinyauth's ACL groups
    groups = [ "wheel" ] ++ lib.attrNames (lib.filterAttrs (_: a: a.auth or false && a ? host) enabled);
    apps = lib.mapAttrsToList (n: a:
    {
      app = n;
      name = a.oidc.name or (lib.toUpper (lib.substring 0 1 n) + lib.substring 1 (-1) n);
      public = a.oidc.public or false;
      callbacks = map (c: if lib.hasInfix "://" c then c else "https://${fqdn a}${c}") a.oidc.callbacks;
      groups = a.oidc.groups or null;
    }) (lib.filterAttrs (_: a: a ? oidc) enabled);
  });

  # LAN clients go straight to nginx: the apex and every proxied host, apps or not
  splitHorizonHosts =
    [ config.proxy.domain ]
    ++ map (h: "${h}.${config.proxy.domain}")
      (lib.unique (lib.filter (h: h != "@") (lib.attrNames config.proxy.hosts)
        ++ lib.filter (h: !lib.hasPrefix "*" h) cfg.dnsOnly));

  # AdGuard rewrites: the apex and every proxied name, dnsOnly ones too ("*.mc" covers <label>.mc)
  rewrites = lib.optionals (cfg.lanAddress != null)
    (map (d: "\n        - domain: \"${d}\"\n          answer: ${cfg.lanAddress}")
      ([ config.proxy.domain ]
        ++ map (h: "${h}.${config.proxy.domain}")
          (lib.unique (lib.filter (h: h != "@") (lib.attrNames config.proxy.hosts) ++ cfg.dnsOnly))));

  # tinyauth ACLs per forward-auth app: members of wheel or the app's own group
  tinyauthAcl = lib.concatMapStrings (n:
    # tinyauth reads "_" as nesting, so the key segment has no separators
    let env = lib.toUpper (lib.replaceStrings [ "-" ] [ "" ] n);
    in
    "            - name: TINYAUTH_APPS_${env}_CONFIG_DOMAIN\n"
    + "              value: \"${fqdn enabled.${n}}\"\n"
    + "            - name: TINYAUTH_APPS_${env}_OAUTH_GROUPS\n"
    + "              value: \"wheel,${n}\"\n")
    (lib.attrNames (lib.filterAttrs (_: a: a.auth or false && a ? host) enabled));

  vars =
  {
    domain = config.proxy.domain;
    "tinyauth.acl" = tinyauthAcl;
    tz = config.time.timeZone;
    inherit uid username email alertTopic;
    useruid = config.users.users.${username}.uid;
    usergid = config.ids.gids.users;
    render = config.ids.gids.render;
    gpu = cfg.gpuResource;
    # AdGuard's rewrites list, as YAML
    "adguard.rewrites" = lib.concatStrings rewrites;
    # Unbound on the host (AdGuard shares its network), else the DoH resolvers that are also its fallback
    "adguard.upstreams" = lib.concatMapStrings (u: "\n        - ${u}")
      (if config.lanServices.unbound.enable then [ "127.0.0.1:${toString config.lanServices.unbound.port}" ]
       else [ "https://one.one.one.one/dns-query" "https://dns.quad9.net/dns-query" ]);
    "adguard.dhcp" = config.lanServices.dhcp.yaml;
    # what NetAlertX and UpSnap scan
    lanSubnet = lan.subnet;
    lanInterface = config.lanServices.dhcp.interface;
    # AdGuard's DoT/DoQ cert: NixOS ACME's directory, read by nginx's group (see the adguard manifest)
    certdir = "/var/lib/acme/${config.proxy.domain}";
    nginxgid = config.ids.gids.nginx;
    lanAddress = if cfg.lanAddress != null then cfg.lanAddress else "127.0.0.1";
    inherit (st) state cache scratch bulk;
    # the recolor pod's ConfigMap, indented for the block scalar in manifests/recolor.yaml
    "recolor.py" = lib.concatStringsSep "\n    " (lib.splitString "\n" (builtins.readFile ./recolor/recolor.py));
    "recolor.presets" = lib.concatStringsSep "\n    " (lib.splitString "\n" (builtins.readFile recolorPresets));
    "presets.checksum" = builtins.hashFile "sha256" recolorPresets;
    # host services glance lists, behind the same nginx
    "metrics.host" = "${config.monitoring.metricsHost}.${config.proxy.domain}";
    "disks.host" = "${config.monitoring.disksHost}.${config.proxy.domain}";
    # one theme CSS per scheme in lib/themes.nix, the only ones offered; the host's own scheme is the default
    "forgejo.themes" = forgejoThemes;
    "forgejo.logo" = forgejoLogo;
    "forgejo.uiThemes" = lib.concatStringsSep "," (lib.attrNames themeTable);
    "forgejo.defaultTheme" = themeName;
  }
  # every app's, so gatus and glance can list the others
  // glanceVars
  // lib.concatMapAttrs (n: a: lib.optionalAttrs (a ? host)
  {
    "${n}.host" = fqdn a;
    "${n}.port" = a.port;
  }) apps;

  # Glance's monitor widgets from glance-tiles.nix, as YAML for the widgets list in manifests/glance.yaml
  glanceTiles = import ./glance-tiles.nix;
  glanceSite = n: t:
    let
      url = if t ? url then t.url vars else "https://${fqdn enabled.${n}}";
      check =
        if t ? url || t.public or false then url + (t.check or "/")
        else "http://${t.svc or n}.${n}.svc${lib.optionalString (t ? port) ":${toString t.port}"}${t.check or "/"}";
    in
    "                  - title: ${t.title}\n"
    + "                    url: \"${url}\"\n"
    + "                    check-url: ${check}\n"
    + lib.optionalString (t ? altStatus)
      "                    alt-status-codes: [${lib.concatMapStringsSep ", " toString t.altStatus}]\n"
    + "                    icon: ${t.icon}\n";
  # disabled apps drop out
  glanceShown = n: glanceTiles.tiles.${n} ? url || (enabled.${n} or { }) ? host;
  glanceGroup = g: glanceMonitor g.title g.tiles;
  glanceMonitor = title: names:
    let shown = lib.filter glanceShown names;
    in lib.optionalString (shown != [ ])
      ("              - type: monitor\n                title: ${title}\n                cache: 1m\n                sites:\n"
        + lib.concatMapStrings (n: glanceSite n glanceTiles.tiles.${n}) shown);
  # apps with a host and no tile yet: named after themselves until glance-tiles.nix has them
  glanceNew = lib.filter (n: n != "glance" && !(glanceTiles.tiles ? ${n})) (lib.attrNames proxied);
  glanceVars =
  {
    "glance.pinned" = glanceMonitor "Pinned" glanceTiles.pinned;
    "glance.new" = lib.optionalString (glanceNew != [ ])
      ("              - type: monitor\n                title: New, not in glance-tiles.nix yet\n                cache: 1m\n                sites:\n"
        + lib.concatMapStrings (n: glanceSite n { title = n; icon = "mdi:new-box"; }) glanceNew);
  }
  // lib.genAttrs' (lib.unique (map (g: g.page) glanceTiles.groups)) (page: lib.nameValuePair "glance.page.${page}"
    (lib.concatMapStrings glanceGroup (lib.filter (g: g.page == page) glanceTiles.groups)));

  manifest = name: pkgs.writeText "${name}.yaml" (subst vars (builtins.readFile ./manifests/${name}.yaml));
  manifests = lib.unique (lib.concatLists (lib.mapAttrsToList (n: a: [ n ] ++ a.extra or [ ]) enabled));

  secretSpec = pkgs.writeText "k3s-app-secrets" (lib.concatStrings (lib.mapAttrsToList
    (n: a: lib.optionalString (a ? secrets) "${n} ${n} ${lib.concatStringsSep " " a.secrets}\n")
    enabled));

  # unique: apps may share a dir (jellyfin's and navidrome's music)
  dirRules = pkgs.writeText "k3s-app-dirs.conf" (lib.concatLines (lib.unique
    ([ (root st.state) ] ++ lib.concatLists (lib.mapAttrsToList (_: a: a.dirs or [ ]) enabled))));

  lanPorts = proto: lib.concatLists (lib.mapAttrsToList (_: a: a.lan.${proto} or [ ]) enabled);

  # one preset per theme in lib/themes.nix: its base16 palette, primary applied as in modules/theme/stylix.nix
  recolorPresets = pkgs.runCommand "recolor-presets.json"
  {
    nativeBuildInputs = [ pkgs.yq-go pkgs.jq ];
  }
  ''
    mkdir parts
    ${lib.concatStrings (lib.mapAttrsToList (name: t: ''
      yq -o json '.palette' ${pkgs.base16-schemes}/share/themes/${t.scheme}.yaml \
        | jq -c --arg primary "${t.primary or ""}" '
            (if $primary != "" then .base0D = $primary | .base0E = $primary else . end)
            | {(${builtins.toJSON name}): [.base00, .base01, .base02, .base03, .base04, .base05, .base06, .base07, .base08, .base09, .base0A, .base0B, .base0C, .base0D, .base0E, .base0F]}' \
        > parts/${name}.json
    '') themeTable)}
    # every other base16 scheme Stylix ships, under its own name
    for f in ${pkgs.base16-schemes}/share/themes/*.yaml; do
      name=$(basename "$f" .yaml)
      case " ${lib.concatStringsSep " " (lib.attrNames themeTable)} " in
        *" $name "*) continue ;;
      esac
      yq -o json '.palette' "$f" \
        | jq -c --arg name "$name" '{($name): [.base00, .base01, .base02, .base03, .base04, .base05, .base06, .base07, .base08, .base09, .base0A, .base0B, .base0C, .base0D, .base0E, .base0F]}' \
        > "parts/scheme-$name.json"
    done
    jq -s --arg default ${lib.escapeShellArg themeName} '{ default: $default, presets: add }' parts/*.json > $out
  '';

in
{
  options.k3s =
  {
    apps = lib.mkOption
    {
      type = lib.types.listOf (lib.types.enum (lib.attrNames apps));
      default = [ ];
      example = [ "vaultwarden" "jellyfin" ];
      description = "Workloads to run on k3s, each proxied at its subdomain of proxy.domain.";
    };

    lanAddress = lib.mkOption
    {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "192.168.1.10";
      description = ''
        This host's LAN address. AdGuard answers the domain and every app's subdomain with it
        (split-horizon), so LAN clients reach nginx directly; needs proxy.lanSubnets.
      '';
    };

    gpuResource = lib.mkOption
    {
      type = lib.types.str;
      default = "gpu.intel.com/i915";
      example = "gpu.intel.com/xe";
      description = "Device plugin resource Jellyfin asks for: i915 for Arc A-series, xe for B-series.";
    };

    # for other modules
    onFailure = lib.mkOption
    {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = lib.optional (cfg.enable && enabled ? ntfy) "ntfy-alert@%n.service";
      description = "OnFailure= units that push the failure to ntfy, empty without ntfy.";
    };

    postgres = lib.mkOption
    {
      type = lib.types.listOf lib.types.attrs;
      readOnly = true;
      default = lib.mapAttrsToList (n: a: a.postgres // { namespace = n; })
        (lib.filterAttrs (_: a: a ? postgres) enabled);
      description = "Postgres deployments of the enabled apps, for backups.";
    };

    dnsOnly = lib.mkOption
    {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = lib.concatMap (a: a.dnsOnly) (lib.attrValues (lib.filterAttrs (_: a: a ? dnsOnly) enabled));
      description = "Subdomains of the enabled apps that ddns points here without Cloudflare's proxy.";
    };

    storage =
    {
      state = lib.mkOption
      {
        type = lib.types.str;
        default = "/srv/apps";
        description = "Small, hot app state and databases; the system SSD.";
      };
      cache = lib.mkOption
      {
        type = lib.types.str;
        default = "/srv/cache";
        description = "Regenerable, read-mostly caches: thumbnails, metadata, ML models.";
      };
      scratch = lib.mkOption
      {
        type = lib.types.str;
        default = "/srv/scratch";
        description = "Write-heavy throwaway data: transcodes, encoded video.";
      };
      bulk = lib.mkOption
      {
        type = lib.types.str;
        default = "/srv/tank";
        description = "Irreplaceable bulk data: music, video, photos, documents.";
      };
    };
  };

  config = lib.mkIf (cfg.enable && cfg.apps != [ ])
  {
    assertions =
    [
      {
        assertion = config.proxy.enable;
        message = "k3s.apps are reached through nginx: enable proxy";
      }
      {
        assertion = !(enabled ? adguard) || config.proxy.tls == "acme";
        message = "adguard's DoT/DoQ cert is the ACME one: set proxy.tls to acme";
      }
      {
        assertion = cfg.lanAddress == null || config.proxy.lanSubnets != [ ];
        message = "k3s.lanAddress sends LAN clients to nginx directly: set proxy.lanSubnets so it lets them in";
      }
      {
        assertion = !(enabled ? tinyauth) || enabled ? pocket-id;
        message = "tinyauth logs in through Pocket ID: add pocket-id to k3s.apps";
      }
    ];

    # what the NixOS default gives the first user, pinned: pods run as it
    users.users.${username}.uid = lib.mkDefault 1000;

    services.k3s =
    {
      # nginx proxies to them; nothing on the LAN gets around it
      extraFlags = [ "--kube-proxy-arg=nodeport-addresses=127.0.0.0/8" ];
      manifests = lib.listToAttrs (map (name:
      {
        name = "app-${name}";
        value.source = manifest name;
      }) manifests)
      # split-horizon in the cluster: pods resolve proxied hosts to lanAddress (no hairpin)
      # (own .server block, so CoreDNS does not duplicate NodeHosts)
      // lib.optionalAttrs (cfg.lanAddress != null)
      {
        coredns-custom.content =
        {
          apiVersion = "v1";
          kind = "ConfigMap";
          metadata =
          {
            name = "coredns-custom";
            namespace = "kube-system";
          };
          data."${config.proxy.domain}.server" = ''
            ${config.proxy.domain}:53 {
              errors
              cache 30
              hosts {
            ${lib.concatMapStrings (h: "    ${cfg.lanAddress} ${h}\n") splitHorizonHosts}    fallthrough
              }
              forward . /etc/resolv.conf
            }
          '';
        };
      };
    };

    proxy.hosts = lib.mapAttrs' (_: a: lib.nameValuePair a.host
    {
      inherit (a) port;
      maxBodySize = a.body or null;
      readTimeout = a.timeout or null;
      forwardedFor = a.forwardedFor or true;
      errorPages = a.errorPages or true;
      auth = a.auth or false;
      authSkip = a.authSkip or [ ];
      authSkipToken = a.authSkipToken or false;
      anubis = a.anubis or true;
      analytics = a.analytics or true;
    }) proxied;

    proxy.analytics = lib.mkIf (enabled ? goatcounter) "https://${fqdn enabled.goatcounter}";

    proxy.authRequest = lib.mkIf (enabled ? tinyauth) "http://127.0.0.1:${toString apps.tinyauth.port}/api/auth/nginx";

    # hostPorts bypass INPUT, but host-network pods (adguard) need these open
    networking.firewall.allowedTCPPorts = lanPorts "tcp";
    networking.firewall.allowedUDPPorts = lanPorts "udp";

    # AdGuard reads the cert from a hostPath, so restart it after each renewal
    security.acme.certs = lib.mkIf ((enabled ? adguard) && config.proxy.tls == "acme")
    {
      ${config.proxy.domain}.postRun = ''
        ${config.services.k3s.package}/bin/k3s kubectl -n adguard rollout restart deployment/adguard \
          || echo "adguard: restart failed, run: kubectl -n adguard rollout restart deployment/adguard" >&2
      '';
    };

    # only once every disk is mounted: pods fail rather than fill the system SSD
    systemd.services.k3s-app-dirs =
    {
      wantedBy = [ "k3s.service" ];
      before = [ "k3s.service" ];
      unitConfig.RequiresMountsFor = [ st.state st.cache st.scratch st.bulk ];
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${config.systemd.package}/bin/systemd-tmpfiles --create ${dirRules}";
      };
    };

    # random passwords and keys, generated in the cluster, never in the store or git
    systemd.services.k3s-app-secrets =
    {
      wantedBy = [ "multi-user.target" ];
      wants = [ "k3s.service" ];
      after = [ "k3s.service" ];
      path = [ config.services.k3s.package pkgs.openssl pkgs.coreutils pkgs.mkpasswd ];
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        UMask = "0077";
        TimeoutStartSec = "6min";
        ExecStart = "${pkgs.bash}/bin/bash ${./secrets.sh} ${secretSpec}";
      };
    };

    # Pocket ID clients, groups and <app>-oidc Secrets from oidcSpec; runs before pruning,
    # which would otherwise take the old sealed Secrets along
    systemd.services.k3s-oidc-sync = lib.mkIf (enabled ? pocket-id)
    {
      wantedBy = [ "multi-user.target" ];
      wants = [ "k3s.service" ];
      after = [ "k3s.service" "k3s-app-secrets.service" ];
      before = [ "k3s-prune-manifests.service" ];
      path = [ config.services.k3s.package pkgs.curl pkgs.jq pkgs.openssl pkgs.coreutils pkgs.gnugrep ];
      unitConfig.OnFailure = cfg.onFailure;
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        UMask = "0077";
        TimeoutStartSec = "15min";
        ExecStart = "${pkgs.bash}/bin/bash ${./oidc-sync.sh} ${oidcSpec} ${toString apps.pocket-id.port}";
      };
    };

    # OnFailure=ntfy-alert@%n.service: the unit's last log lines to the alerts topic
    systemd.services."ntfy-alert@" = lib.mkIf (enabled ? ntfy)
    {
      description = "Push %i's failure to ntfy";
      path = [ config.services.k3s.package pkgs.coreutils pkgs.curl pkgs.inetutils config.systemd.package ];
      serviceConfig =
      {
        Type = "oneshot";
        UMask = "0077";
        ExecStart = "${pkgs.bash}/bin/bash ${./ntfy-alert.sh} %i ${toString apps.ntfy.port} ${alertTopic}";
      };
    };
  };
}
