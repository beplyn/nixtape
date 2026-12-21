{
  config,
  lib,
  pkgs,
  ...
}:

# A Forgejo Actions runner for the k3s forgejo, running jobs straight on this host (label
# `hoststop`, type host): they use its Nix store and daemon, so a build is cached between runs.
# Runs the twice-weekly ISO release (.forgejo/workflows/iso.yml, docs/iso.md).
# Register it once: Site administration > Actions > Runners > Create new runner, put the UUID
# in `forgejoRunner.uuid` and give rebuild the token when it asks.
let
  cfg = config.forgejoRunner;
  tokenFile = "/var/secrets/forgejo-runner.token";
in
{
  options.forgejoRunner =
  {
    enable = lib.mkEnableOption "a Forgejo Actions runner that runs jobs on this host";

    uuid = lib.mkOption
    {
      type = lib.types.str;
      default = "";
      example = "c9e50be9-a7c3-4aee-ba35-624c4ff8c519";
      description = "The runner's UUID from Forgejo (not a secret); the runner stays off until it's set.";
    };

    url = lib.mkOption
    {
      type = lib.types.str;
      # the forgejo app's NodePort (k3s/apps.nix): no nginx, anubis or upload limit in between
      default = "http://127.0.0.1:30030/";
      description = "Where the runner reaches Forgejo.";
    };

    label = lib.mkOption
    {
      type = lib.types.str;
      default = config.networking.hostName;
      description = "The `runs-on` name of this runner's jobs.";
    };
  };

  config = lib.mkIf cfg.enable
  {
    # asked for once the UUID is set: before that the unit is masked and can't be restarted
    rebuild.secrets = lib.mkIf (cfg.uuid != "")
    {
      ${tokenFile} =
      {
        description = "Forgejo runner token (Site administration > Actions > Runners > Create new runner)";
        restart = [ "forgejo-runner-${cfg.label}.service" ];
      };
    };

    services.forgejo-runner =
    {
      instances.${cfg.label} =
      {
        enable = cfg.uuid != "";
        settings =
        {
          runner =
          {
            labels = [ "${cfg.label}:host" ];
            # one ISO build at a time is plenty for this machine
            capacity = 1;
            # an ISO build with a cold store takes a while
            timeout = "6h";
          };
          server.connections.default =
          {
            inherit (cfg) url uuid;
          };
        };
        secrets.server.connections.default.token_url = tokenFile;
        # what the jobs find on PATH: nix through the host's daemon, and the release tools
        hostPackages = with pkgs;
        [
          bash
          coreutils
          findutils
          gnugrep
          gnused
          gawk
          curl
          jq
          git
          gh
          nodejs
          config.nix.package
        ];
      };
    };
  };
}
