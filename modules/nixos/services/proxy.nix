{
  config,
  lib,
  pkgs,
  email,
  ...
}:

# nginx behind Cloudflare, no tunnel; secrets in /var/secrets, not the store
let
  cfg = config.proxy;
  secrets = "/var/secrets";
  # nginx isn't root; systemd copies root-only files here
  creds = "/run/credentials/nginx.service";

  # https://www.cloudflare.com/ips/
  cloudflareIPs =
  [
    "173.245.48.0/20"
    "103.21.244.0/22"
    "103.22.200.0/22"
    "103.31.4.0/22"
    "141.101.64.0/18"
    "108.162.192.0/18"
    "190.93.240.0/20"
    "188.114.96.0/20"
    "197.234.240.0/22"
    "198.41.128.0/17"
    "162.158.0.0/15"
    "104.16.0.0/13"
    "104.24.0.0/14"
    "172.64.0.0/13"
    "131.0.72.0/22"
    "2400:cb00::/32"
    "2606:4700::/32"
    "2803:f800::/32"
    "2405:b500::/32"
    "2405:8100::/32"
    "2a06:98c0::/29"
    "2c0f:f248::/32"
  ];

  # "@" is the apex
  fqdn = name: if name == "@" then cfg.domain else "${name}.${cfg.domain}";

  tls =
    if cfg.tls == "acme" then
      { useACMEHost = cfg.domain; }
    else
      {
        sslCertificate = "${creds}/cert.pem";
        sslCertificateKey = "${creds}/key.pem";
      };

  # cats theme of tarampampam/error-pages, pre-rendered, from the store
  catsPages = pkgs.fetchzip
  {
    url = "https://github.com/tarampampam/error-pages/releases/download/v4.2.8/error-pages-static.zip";
    hash = "sha256-Il2DSxlu/fsmAm1e2huCwHZXH92EKXUHQj9TjQVWfwo=";
    stripRoot = false;
  };

  # with proxy.theme.errorStyle, each page gets it before </head>
  errorPages = if cfg.theme.errorStyle == null then "${catsPages}/cats" else
    pkgs.runCommand "error-pages-themed" { style = "<style>${cfg.theme.errorStyle}</style>"; }
    ''
      cp -r ${catsPages}/cats $out
      chmod -R u+w $out
      for f in $out/*.html; do
        substituteInPlace "$f" --replace-fail "</head>" "$style</head>"
      done
    '';

  errorCodes = [ 400 404 405 408 413 429 500 502 503 504 ];

  # no "=": it would send the page's 200 instead of the error
  errorPageDirectives =
  lib.concatMapStrings (code: "error_page ${toString code} /_errors/${toString code}.html;\n") errorCodes;

  errorLocations =
  {
    "/_errors/" =
    {
      extraConfig = ''
        internal;
        alias ${errorPages}/;
      '';
    };
  };

  # Host, X-Real-IP, X-Forwarded-* from recommendedProxySettings
  upstream = host: extra:
  {
    proxyPass = "http://${host.address}:${toString host.port}";
    # Upgrade + Connection
    proxyWebsockets = host.websockets;
    extraConfig = extra + lib.optionalString host.errorPages (errorPageDirectives
    # intercept upstream errors for error_page; auth hosts keep their own 401/403
    + lib.optionalString (!host.auth) "proxy_intercept_errors on;\n");
  };

  # "@" isn't a valid instance name
  anubisName = name: if name == "@" then "apex" else name;
  anubisSocket = name: "/run/anubis/anubis-${anubisName name}/anubis.sock";

  limitedHosts = lib.filterAttrs (_: h: h.rateLimit != null) cfg.hosts;
  limitZone = name: "limit_${anubisName name}";

  anubisHosts = lib.filterAttrs (_: h: h.anubis) cfg.hosts;
  anubisKey = pkgs.writeShellApplication
  {
    name = "anubis-key";
    runtimeInputs = [ pkgs.coreutils ];
    text = builtins.readFile ./anubis-key.sh;
  };

  # anubis hosts: "/" goes to the anubis socket, which forwards upstream
  front = name: host: extra:
  (upstream host extra)
  // lib.optionalAttrs host.anubis { proxyPass = "http://unix:${anubisSocket name}"; };

  # GoatCounter's count.js in every HTML page, after a same-origin script that prefixes
  # the host to each path (so a "script-src 'self'" CSP still runs it)
  analyticsConfig = pkgs.writeText "goatcounter-path.js"
    "window.goatcounter = { path: function (p) { return location.host + p; } };\n";
  # what goes before </head>: the palette's theme-color, the host's stylesheet, then
  # GoatCounter (theme-color rides along; a host with neither gets no sub_filter)
  headTags = host: lib.optionalString (cfg.theme.color != null && tags host != "")
    ''<meta name="theme-color" content="${cfg.theme.color}">'' + tags host;
  tags = host:
    lib.optionalString (cfg.theme.assets != null && host.stylesheet != null)
      ''<link rel="stylesheet" href="/_theme/${host.stylesheet}?v=${cfg.theme.version}">''
    + lib.optionalString (cfg.analytics != null && host.analytics)
      ''<script src="/_goatcounter.js"></script><script data-goatcounter="${cfg.analytics}/count" async src="${cfg.analytics}/count.js"></script>'';
  headInject = host: lib.optionalString (headTags host != "") ''
    # uncompressed for sub_filter; nginx gzips it again
    proxy_set_header Accept-Encoding "";
    sub_filter_once on;
    sub_filter '</head>' '${headTags host}</head>';
  '';
  # the palette's stylesheets, wallpaper and logo, on every host (no login: nothing private)
  themeLocations = lib.optionalAttrs (cfg.theme.assets != null)
  {
    "^~ /_theme/" =
    {
      alias = "${cfg.theme.assets}/";
      extraConfig = "expires 1h;";
    };
  };
  analyticsLocations = host: lib.optionalAttrs (cfg.analytics != null && host.analytics)
  {
    "= /_goatcounter.js" =
    {
      alias = analyticsConfig;
      extraConfig = "default_type application/javascript;";
    };
  };

  noRemoteUser = ''
    proxy_set_header Remote-User "";
    proxy_set_header Remote-Email "";
  '';

  vhost = name: host:
  {
    name = fqdn name;
    value = tls //
    {
      forceSSL = true;
      locations =
      {
        # logged out: redirect to login. Remote-* are overwritten (cleared without auth),
        # so clients can't fake them
        # no forwardedFor: recommended headers would add X-Forwarded-For back; it and
        # X-Forwarded-Server are cleared by name, so gixy sees the drop is meant
        "/" = (front name host ((if !host.auth then noRemoteUser else ''
          auth_request /tinyauth;
          auth_request_set $auth_location $upstream_http_x_tinyauth_location;
          auth_request_set $auth_user $upstream_http_remote_user;
          auth_request_set $auth_email $upstream_http_remote_email;
          error_page 401 403 =302 $auth_location;
          proxy_set_header Remote-User $auth_user;
          proxy_set_header Remote-Email $auth_email;
        '') + headInject host + lib.optionalString (!host.forwardedFor) ''
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;
          proxy_set_header X-Forwarded-For "";
          proxy_set_header X-Forwarded-Server "";
        ''))
        // lib.optionalAttrs (!host.forwardedFor) { recommendedProxySettings = false; };
        # tinyauth rejects X-Forwarded-Host/-Uri: no recommendedProxySettings. The http-level
        # headers it doesn't get are named here (nginx's default Host, the rest unsent) for gixy
        "= /tinyauth" = lib.mkIf host.auth
        {
          proxyPass = cfg.authRequest;
          recommendedProxySettings = false;
          extraConfig = ''
            internal;
            proxy_pass_request_body off;
            proxy_set_header Content-Length "";
            proxy_set_header X-Original-URL $scheme://$host$request_uri;
            proxy_set_header X-Original-Method $request_method;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Host "";
            proxy_set_header X-Forwarded-Uri "";
            proxy_set_header Host $proxy_host;
            proxy_set_header X-Forwarded-Proto "";
            proxy_set_header X-Forwarded-Server "";
          ''
          # API token or basic auth: the app checks it, no Remote-* from here
          + lib.optionalString host.authSkipToken ''
            if ($http_authorization != "") { return 200; }
          '';
        };
      }
      # apps with their own clients log in themselves; no Remote-User
      // lib.genAttrs (lib.optionals host.auth host.authSkip) (_: upstream host noRemoteUser)
      // analyticsLocations host
      // themeLocations
      // errorLocations;
      extraConfig = lib.optionalString cfg.cloudflareOnly ''
        # skipped Cloudflare and not on the LAN
        if ($allowed_peer = 0) { return 444; }
      ''
      + lib.optionalString (host.maxBodySize != null) ''
        client_max_body_size ${host.maxBodySize};
      ''
      + lib.optionalString (host.readTimeout != null) ''
        proxy_read_timeout ${host.readTimeout};
      ''
      # nodelay: a page's assets come at once, past the burst it's a 429
      + lib.optionalString (host.rateLimit != null) ''
        limit_req zone=${limitZone name} burst=${toString host.rateLimit.burst} nodelay;
        limit_req_status 429;
      ''
      + lib.optionalString cfg.originPulls ''
        ssl_client_certificate ${creds}/origin-pull-ca.pem;
        ssl_verify_client on;
      '';
    };
  };
in
{
  options.proxy =
  {
    enable = lib.mkEnableOption "Nginx behind Cloudflare's proxy, with Cloudflare dynamic DNS";

    domain = lib.mkOption
    {
      type = lib.types.str;
      example = "example.com";
      description = "Cloudflare zone the services live under.";
    };

    tls = lib.mkOption
    {
      type = lib.types.enum [ "acme" "origin" ];
      default = "acme";
      description = ''
        Origin certificate for Cloudflare's Full (Strict) mode.
        acme: Let's Encrypt wildcard via DNS-01, token in ${secrets}/acme-cloudflare.env.
        origin: Cloudflare Origin CA at ${secrets}/certs/{cert,key}.pem.
      '';
    };

    originPulls = lib.mkOption
    {
      type = lib.types.bool;
      default = false;
      description = ''
        Require Cloudflare's Authenticated Origin Pulls client certificate,
        CA at ${secrets}/certs/origin-pull-ca.pem.
      '';
    };

    dyndns = lib.mkOption
    {
      type = lib.types.bool;
      default = true;
      description = "Keep the records pointed here with cloudflare-dyndns; off when something else does it.";
    };

    acmeEnvFile = lib.mkOption
    {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/acme-cloudflare/env";
      description = ''
        Env file with CF_DNS_API_TOKEN provided by something else.
        null: rebuild asks for it at ''${secrets}/acme-cloudflare.env.
      '';
    };

    cloudflareOnly = lib.mkOption
    {
      type = lib.types.bool;
      default = true;
      description = ''
        Answer only Cloudflare and proxy.lanSubnets. Off, anyone asking for one of the hosts by
        name gets in, for DNS-only (unproxied) records; a bare IP or non-Cloudflare peer is still dropped.
      '';
    };

    lanSubnets = lib.mkOption
    {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "192.168.1.0/24" ];
      description = ''
        Local networks let in directly, for split-horizon DNS: no Cloudflare upload cap or
        hairpin NAT, same certificate. They're never taken as Cloudflare, so CF-Connecting-IP
        from them is ignored.
      '';
    };

    ipv6 = lib.mkOption
    {
      type = lib.types.bool;
      default = false;
      description = "Also keep AAAA records updated.";
    };

    analytics = lib.mkOption
    {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "https://stats.example.com";
      description = "GoatCounter's URL, whose script goes into every host's HTML pages (unless the host turns analytics off).";
    };

    theme =
    {
      assets = lib.mkOption
      {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "A directory served at /_theme/ on every host: palette stylesheets, wallpaper and logo.";
      };
      color = lib.mkOption
      {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "#1e1e2e";
        description = "theme-color for browser bars and installed web apps, on hosts already getting tags in their pages; an app's own wins.";
      };
      errorStyle = lib.mkOption
      {
        type = lib.types.nullOr lib.types.lines;
        default = null;
        description = "CSS added to every cats error page, after its own.";
      };
      version = lib.mkOption
      {
        type = lib.types.str;
        default = "";
        description = "Appended to stylesheet links (?v=), so a new theme isn't served from browser caches.";
      };
    };

    authRequest = lib.mkOption
    {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://127.0.0.1:30300/api/auth/nginx";
      description = "Tinyauth's nginx endpoint, which the hosts with auth set ask on every request.";
    };

    hosts = lib.mkOption
    {
      type = lib.types.attrsOf (lib.types.submodule
      {
        options =
        {
          port = lib.mkOption
          {
            type = lib.types.port;
            description = "Upstream port.";
          };
          address = lib.mkOption
          {
            type = lib.types.str;
            default = "127.0.0.1";
            description = "Upstream address.";
          };
          websockets = lib.mkOption
          {
            type = lib.types.bool;
            default = true;
            description = "Pass WebSocket upgrades through.";
          };
          readTimeout = lib.mkOption
          {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "5m";
            description = "Longest wait between two reads from the upstream, for long polls; null keeps nginx's 60s.";
          };
          maxBodySize = lib.mkOption
          {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "100m";
            description = "Largest request body (uploads); null keeps nginx's 1m.";
          };
          rateLimit = lib.mkOption
          {
            type = lib.types.nullOr (lib.types.submodule
            {
              options =
              {
                rate = lib.mkOption
                {
                  type = lib.types.str;
                  example = "10r/s";
                  description = "Sustained requests per client address, as nginx's limit_req_zone takes it.";
                };
                burst = lib.mkOption
                {
                  type = lib.types.ints.unsigned;
                  description = "Requests let through at once above the rate, enough for a page with its assets.";
                };
              };
            });
            default = null;
            example = { rate = "10r/s"; burst = 100; };
            description = "Answer 429 to a client address asking faster than this; null for no limit.";
          };
          forwardedFor = lib.mkOption
          {
            type = lib.types.bool;
            default = true;
            description = "Send X-Forwarded-For upstream; off for apps that reject it (Home Assistant).";
          };
          errorPages = lib.mkOption
          {
            type = lib.types.bool;
            default = true;
            description = "Swap upstream error bodies for the cats pages; off for apps whose clients read the JSON errors.";
          };
          auth = lib.mkOption
          {
            type = lib.types.bool;
            default = false;
            description = ''
              Log in through proxy.authRequest first and pass Remote-User and Remote-Email on.
              Browsers only: app clients and API calls get sent to the login page.
            '';
          };
          authSkip = lib.mkOption
          {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [ "^~ /api/v1/" ];
            description = "nginx locations (modifier and match) left to the app's own login, with no Remote-*.";
          };
          anubis = lib.mkOption
          {
            type = lib.types.bool;
            default = false;
            description = "Put Anubis in front of \"/\" to block AI scrapers; authSkip paths skip it.";
          };
          analytics = lib.mkOption
          {
            type = lib.types.bool;
            default = true;
            description = "Count page views with proxy.analytics, when it is set.";
          };
          stylesheet = lib.mkOption
          {
            type = lib.types.nullOr lib.types.str;
            default = null;
            example = "jellyfin.css";
            description = "A file in proxy.theme.assets linked into the host's HTML pages, after the app's own styles.";
          };
          authSkipToken = lib.mkOption
          {
            type = lib.types.bool;
            default = false;
            description = "Let requests with an Authorization header through to the app, with no Remote-*.";
          };
        };
      });
      default = { };
      example = { git.port = 3000; };
      description = "Subdomains (\"@\" for the apex) to reverse proxy, each to a local upstream.";
    };
  };

  config = lib.mkIf cfg.enable
  {
    assertions =
    [
      {
        assertion = !(cfg.originPulls && cfg.lanSubnets != [ ]);
        message = "proxy.originPulls rejects LAN clients, which have no Cloudflare client certificate";
      }
      {
        assertion = cfg.authRequest != null || !lib.any (h: h.auth) (lib.attrValues cfg.hosts);
        message = "proxy.hosts with auth need proxy.authRequest";
      }
    ];

    networking.firewall.allowedTCPPorts = [ 80 443 ];

    # an anubis instance per host, forwarding upstream over a socket nginx reaches
    services.anubis.instances = lib.mapAttrs' (name: host: lib.nameValuePair (anubisName name)
    {
      settings =
      {
        BIND = anubisSocket name;
        TARGET = "http://${host.address}:${toString host.port}";
        # a random key per start would void every pass cookie on restart
        ED25519_PRIVATE_KEY_HEX_FILE = "/var/lib/anubis-${anubisName name}/key";
      };
      # browsers fetch manifests without cookies, so they'd never pass
      policy.extraBots =
      [
        {
          name = "web-app-manifest";
          path_regex = "^/(.*/)?(manifest\\.json|site\\.webmanifest|manifest\\.webmanifest)$";
          action = "ALLOW";
        }
      ];
    }) anubisHosts;
    users.users.nginx.extraGroups = lib.optional (anubisHosts != { }) "anubis";

    # rebuild asks for whichever are missing
    rebuild.secrets =
      lib.optionalAttrs cfg.dyndns
      {
        "${secrets}/cloudflare-ddns.token" =
        {
          description = "Cloudflare API token (Zone.DNS edit) for dyndns";
          restart = [ "cloudflare-dyndns.service" ];
        };
      }
    // lib.optionalAttrs (cfg.tls == "acme" && cfg.acmeEnvFile == null)
    {
      "${secrets}/acme-cloudflare.env" =
      {
        description = "Cloudflare API token (Zone.DNS edit) for ACME DNS-01";
        prefix = "CF_DNS_API_TOKEN=";
        restart = [ "acme-order-renew-${cfg.domain}.service" ];
      };
    }
    // lib.optionalAttrs (cfg.tls == "origin")
    {
      "${secrets}/certs/cert.pem" =
      {
        description = "Cloudflare Origin CA certificate";
        file = true;
        restart = [ "nginx.service" ];
      };
      "${secrets}/certs/key.pem" =
      {
        description = "Cloudflare Origin CA private key";
        file = true;
        restart = [ "nginx.service" ];
      };
    }
    // lib.optionalAttrs cfg.originPulls
    {
      "${secrets}/certs/origin-pull-ca.pem" =
      {
        description = "Cloudflare Authenticated Origin Pulls CA";
        file = true;
        restart = [ "nginx.service" ];
      };
    };

    services.cloudflare-dyndns =
    {
      enable = cfg.dyndns;
      apiTokenFile = "${secrets}/cloudflare-ddns.token";
      domains = if cfg.hosts == { } then [ cfg.domain ] else map fqdn (lib.attrNames cfg.hosts);
      proxied = true;
      inherit (cfg) ipv6;
    };

    security.acme = lib.mkIf (cfg.tls == "acme")
    {
      acceptTerms = true;
      defaults.email = email;
      certs.${cfg.domain} =
      {
        extraDomainNames = [ "*.${cfg.domain}" ];
        dnsProvider = "cloudflare";
        # the LAN resolver caches the missing TXT record past lego's timeout
        dnsResolver = "1.1.1.1:53";
        # CF_DNS_API_TOKEN=...
        environmentFile = if cfg.acmeEnvFile == null then "${secrets}/acme-cloudflare.env" else cfg.acmeEnvFile;
        group = config.services.nginx.group;
      };
    };

    systemd.services =
    {
      nginx.serviceConfig.LoadCredential =
        lib.optionals (cfg.tls == "origin")
        [
          "cert.pem:${secrets}/certs/cert.pem"
          "key.pem:${secrets}/certs/key.pem"
        ]
        ++ lib.optional cfg.originPulls "origin-pull-ca.pem:${secrets}/certs/origin-pull-ca.pem";
    }
    # key in the instance's state dir, made before the first start
    // lib.mapAttrs' (name: _: lib.nameValuePair "anubis-${anubisName name}"
    {
      serviceConfig =
      {
        StateDirectory = "anubis-${anubisName name}";
        ExecStartPre = lib.getExe anubisKey;
      };
    }) anubisHosts;

    services.nginx =
    {
      enable = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      recommendedOptimisation = true;
      recommendedGzipSettings = true;

      # real client IP from CF-Connecting-IP only when Cloudflare sent it;
      # $allowed_peer checks the actual peer
      # buffers outside /tmp: nginx's private /tmp loses them and uploads 500
      commonHttpConfig = ''
        client_body_temp_path /var/cache/nginx/client_body;
        proxy_temp_path /var/cache/nginx/proxy;
        ${lib.concatMapStrings (ip: "set_real_ip_from ${ip};\n") cloudflareIPs}
        real_ip_header CF-Connecting-IP;
      ''
      # by the real client IP from above; 10m holds about 80k addresses
      + lib.concatMapStrings (name: ''
        limit_req_zone $binary_remote_addr zone=${limitZone name}:10m rate=${cfg.hosts.${name}.rateLimit.rate};
      '') (lib.attrNames limitedHosts)
      + lib.optionalString cfg.cloudflareOnly ''

        geo $realip_remote_addr $allowed_peer
        {
          default 0;
        ${lib.concatMapStrings (ip: "  ${ip} 1;\n") (cloudflareIPs ++ cfg.lanSubnets)}
        }
      '';

      virtualHosts =
      {
        # unknown Host: 404 page; bare IPs and non-Cloudflare peers still dropped
        "_" = tls //
        {
          default = true;
          forceSSL = true;
          locations =
          {
            "/".return = "404";
          }
          // errorLocations;
          extraConfig = lib.optionalString cfg.cloudflareOnly ''
            if ($allowed_peer = 0) { return 444; }
          ''
          + errorPageDirectives;
        };
      }
      // lib.mapAttrs' vhost cfg.hosts;
    };
  };
}
