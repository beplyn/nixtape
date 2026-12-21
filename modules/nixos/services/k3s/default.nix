{ config, lib, pkgs, subst, ... }:

# phase 1: k3s + Sealed Secrets; phase 2: seal the token, enable ddns
let
  cfg = config.k3s;
  manifests = ./manifests;
  sealedToken = manifests + "/cloudflare-api-token.sealed.yaml";
  # the proxy's ACME cert reuses the ddns token
  acmeToken = cfg.ddns.enable && config.proxy.enable && config.proxy.tls == "acme";
  inherit (config.proxy) domain;
  direct = map (h: "${h}.${domain}") cfg.dnsOnly;

  # only the scripts, not the binaries: they call k3s's own kubectl and crictl, so versions match
  completions = pkgs.runCommand "k3s-fish-completions" { }
  ''
    dir=$out/share/fish/vendor_completions.d
    mkdir -p $dir
    cp ${./completions.fish} $dir/k3s.fish
    cp ${pkgs.kubectl}/share/fish/vendor_completions.d/kubectl.fish $dir/
    cp ${pkgs.cri-tools}/share/fish/vendor_completions.d/crictl.fish $dir/
  '';
in
{
  imports =
  [
    ./apps.nix
    ./asf-free
    ./backup
    ./glance.nix
    ./image-update
  ];

  options.k3s =
  {
    enable = lib.mkEnableOption "a single-node k3s server with the Sealed Secrets controller";
    ddns.enable = lib.mkEnableOption "the Cloudflare DDNS workload, needs the sealed token from phase 2";
  };

  config = lib.mkIf cfg.enable
  {
    assertions =
    [
      {
        assertion = !cfg.ddns.enable || builtins.pathExists sealedToken;
        message = "k3s.ddns.enable needs modules/nixos/services/k3s/manifests/cloudflare-api-token.sealed.yaml: seal the token first and git add it";
      }
    ];

    services.k3s =
    {
      enable = true;
      role = "server";
      # kubectl without sudo for wheel
      extraFlags =
        [
          "--write-kubeconfig-mode=0640"
          "--write-kubeconfig-group=wheel"
        ]
      # nginx already owns 80/443
      ++ lib.optionals config.proxy.enable
      [
        "--disable=traefik"
        "--disable=servicelb"
      ];

      # k3s applies these from /var/lib/rancher/k3s/server/manifests
      manifests =
      {
        sealed-secrets.content =
        {
          apiVersion = "helm.cattle.io/v1";
          kind = "HelmChart";
          metadata =
          {
            name = "sealed-secrets";
            namespace = "kube-system";
          };
          spec =
          {
            repo = "https://bitnami.github.io/sealed-secrets";
            chart = "sealed-secrets";
            targetNamespace = "kube-system";
            # kubeseal's default controller name
            valuesContent = ''
              fullnameOverride: sealed-secrets-controller
            '';
          };
        };

        # phase 1, so the SealedSecret never races its namespace
        ddns-namespace.content =
        {
          apiVersion = "v1";
          kind = "Namespace";
          metadata.name = "ddns";
        };
      }
      // lib.optionalAttrs cfg.ddns.enable
      {
        ddns.source = pkgs.writeText "ddns.yaml" (subst
        {
          domains = lib.concatStringsSep "," ([ domain "*.${domain}" ] ++ direct);
          # DNS-only without proxy.cloudflareOnly; else proxied but the apps' non-HTTP subdomains
          proxied =
            if !config.proxy.cloudflareOnly then "false"
            else if direct == [ ] then "true"
            else "!is(${lib.concatStringsSep "," direct})";
        } (builtins.readFile (manifests + "/ddns.yaml")));
        ddns-token.source = sealedToken;
      };
    };

    # the k3s updater takes over the proxy's records
    proxy.dyndns = lib.mkIf cfg.ddns.enable false;
    # and ACME uses its sealed token, so rebuild doesn't ask for another
    proxy.acmeEnvFile = lib.mkIf acmeToken "/run/acme-cloudflare/env";

    # the unsealed Secret as an env file, root-only and never on disk
    systemd.services.acme-cloudflare-token = lib.mkIf acmeToken
    {
      wants = [ "k3s.service" ];
      after = [ "k3s.service" ];
      path = [ config.services.k3s.package pkgs.coreutils ];
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        RuntimeDirectory = "acme-cloudflare";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        TimeoutStartSec = "6min";
      };
      # the controller unseals it a while after k3s starts
      script = ''
        for _ in $(seq 60); do
          token="$(k3s kubectl -n ddns get secret cloudflare-api-token \
            -o jsonpath='{.data.CLOUDFLARE_API_TOKEN}' 2>/dev/null || true)"
          if [ -n "$token" ]; then
            printf 'CF_DNS_API_TOKEN=%s\n' "$(printf '%s' "$token" | base64 -d)" > /run/acme-cloudflare/env
            exit 0
          fi
          sleep 5
        done
        echo "no unsealed cloudflare-api-token in ddns" >&2
        exit 1
      '';
    };
    systemd.services."acme-order-renew-${config.proxy.domain}" = lib.mkIf acmeToken
    {
      requires = [ "acme-cloudflare-token.service" ];
      after = [ "acme-cloudflare-token.service" ];
    };

    # drops the AddOn and link of each manifest no longer here; the keep list is in
    # ExecStart, so a switch that changes the apps runs it again
    systemd.services.k3s-prune-manifests =
    {
      wantedBy = [ "multi-user.target" ];
      wants = [ "k3s.service" ];
      after = [ "k3s.service" "systemd-tmpfiles-resetup.service" ];
      path = [ config.services.k3s.package pkgs.coreutils pkgs.gnugrep ];
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "6min";
        ExecStart = lib.escapeShellArgs
        [
          "${pkgs.bash}/bin/bash"
          ./prune-manifests.sh
          (pkgs.writeText "k3s-manifests-keep"
            (lib.concatMapStrings (m: "${m.target}\n")
              (lib.filter (m: m.enable) (lib.attrValues config.services.k3s.manifests))))
        ];
      };
    };

    environment.variables.KUBECONFIG = "/etc/rancher/k3s/k3s.yaml";
    # k3s already provides kubectl; fish offers k3s's commands on TAB, not paths
    environment.systemPackages = [ pkgs.kubeseal completions ];

    # pods reach the API server on the host through cni0
    networking.firewall.trustedInterfaces = [ "cni0" ];
  };
}
