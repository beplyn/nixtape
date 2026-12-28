{
  config,
  lib,
  pkgs,
  subst,
  username,
  email,
  repo,
  forgejoHost,
  themeName,
  themes,
  headless,
  ...
}:

let
  secrets = config.rebuild.secrets;
  # fish completes these after `rebuild` and `rebuild --host`
  hostNames = lib.attrNames (lib.filterAttrs (_: t: t == "directory") (builtins.readDir ../../../../hosts));
  auto = config.rebuild.auto;
  hostName = config.networking.hostName;
  home = config.users.users.${username}.home;

  autoRebuild = pkgs.writeShellApplication
  {
    name = "auto-rebuild";
    runtimeInputs = with pkgs;
    [
      coreutils
      gitMinimal
      curl
      jq
      config.nix.package
      config.system.build.nixos-rebuild
    ];
    text = builtins.readFile ./auto-rebuild.sh;
  };

  # one `host_secret path what prefix kind units` call per secret
  secretLines = lib.concatStringsSep "\n" (lib.mapAttrsToList
    (path: s: "host_secret " + lib.escapeShellArgs
    [
      path
      s.description
      s.prefix
      (if s.file then "file" else "token")
      (toString s.restart)
    ])
    secrets);

  # rebuild.sh and keys.sh filled in, common.sh prepended
  vars =
  {
    inherit username email forgejoHost themeName hostName;
    desktop = lib.boolToString (!headless);
    hostSecrets = secretLines;
  };
  script = file: subst vars (builtins.readFile ./common.sh + builtins.readFile file);

  # keys: GPG and SSH keys, made when missing
  keys = pkgs.writeShellApplication
  {
    name = "keys";
    runtimeInputs = with pkgs; [ gnupg openssh ];
    text = script ./keys.sh;
  };

  # rebuild: asks for missing secrets and ~/.pfp, then switches
  rebuild = pkgs.writeShellApplication
  {
    name = "rebuild";
    runtimeInputs = with pkgs;
    [
      keys
      nh
      jq
      git
      gnupg
      lutgen
    ]
    # ~/.pfp picker and file secrets
    ++ lib.optional (!headless || lib.any (s: s.file) (lib.attrValues secrets)) fzf
    # ~/.pfp and the greeter wallpaper
    ++ lib.optional (!headless) imagemagick;
    text = script ./rebuild.sh;
  };
  # lists for completions.fish
  completionVars =
  {
    themes = lib.concatStringsSep " " themes;
    hosts = lib.concatStringsSep " " hostNames;
  };
in
{
  # root-only files outside the repo, asked for when missing
  options.rebuild.secrets = lib.mkOption
  {
    type = lib.types.attrsOf (lib.types.submodule
    {
      options =
      {
        description = lib.mkOption
        {
          type = lib.types.str;
          description = "What to ask for.";
        };
        prefix = lib.mkOption
        {
          type = lib.types.str;
          default = "";
          example = "API_TOKEN=";
          description = "Written before the value, for env files.";
        };
        file = lib.mkOption
        {
          type = lib.types.bool;
          default = false;
          description = "Copy a local file (e.g. a PEM) instead of reading a pasted value.";
        };
        restart = lib.mkOption
        {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Units restarted after the secret is written.";
        };
      };
    });
    default = { };
    example = { "/var/secrets/foo.token".description = "Foo API token"; };
    description = "Secret files, keyed by absolute path, that rebuild prompts for.";
  };

  # rebuild.secrets aren't asked for: they must exist already
  options.rebuild.auto =
  {
    enable = lib.mkEnableOption "switching to every new commit on rebuild.auto.branch, without a prompt";

    url = lib.mkOption
    {
      type = lib.types.str;
      default = repo;
      description = "Forgejo repo polled for the branch, over https so it needs no key; its API vouches for each commit's signature.";
    };

    branch = lib.mkOption
    {
      type = lib.types.str;
      default = "master";
      description = "Branch whose newest commit this host switches to, once Forgejo has verified its signature.";
    };

    interval = lib.mkOption
    {
      type = lib.types.str;
      default = "5min";
      description = "How long after one check ends the next one starts.";
    };
  };

  config =
  {
    environment.systemPackages = [ rebuild keys ];

    programs.fish.interactiveShellInit = lib.mkAfter (subst completionVars (builtins.readFile ./completions.fish));

    # or a switch would stop the unit doing it
    systemd.services.auto-rebuild = lib.mkIf auto.enable
    {
      description = "Switch to the newest commit on ${auto.branch}";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      restartIfChanged = false;
      unitConfig.X-StopOnRemoval = false;
      # failure alerts, where there are any (ntfy on k3s)
      unitConfig.OnFailure = config.k3s.onFailure or [ ];
      environment.HOME = "/root";
      serviceConfig =
      {
        Type = "oneshot";
        StateDirectory = "auto-rebuild";
        ExecStart = lib.escapeShellArgs
        [
          (lib.getExe autoRebuild)
          auto.url
          auto.branch
          hostName
          themeName
        ];
      };
    };

    # the prompt, btop and so on in the system's theme: a switch restarts this when the theme
    # changes. "-": a failure here must not fail the deploy
    systemd.services.dotfiles-theme = lib.mkIf auto.enable
    {
      description = "Render the dotfiles in ${themeName}";
      wantedBy = [ "multi-user.target" ];
      unitConfig.RequiresMountsFor = [ home ];
      environment.PATH = lib.mkForce "/etc/profiles/per-user/${username}/bin:/run/current-system/sw/bin";
      serviceConfig =
      {
        Type = "oneshot";
        RemainAfterExit = true;
        User = username;
        TimeoutStartSec = "2min";
        ExecStart = "-${home}/.local/bin/theme ${themeName}";
      };
    };

    systemd.timers.auto-rebuild = lib.mkIf auto.enable
    {
      wantedBy = [ "timers.target" ];
      timerConfig =
      {
        OnBootSec = "2min";
        OnUnitInactiveSec = auto.interval;
      };
    };

    # /var/secrets root-only; the state dir exists at boot
    systemd.tmpfiles.rules = map (dir: "d ${dir} 0700 root root -")
      (lib.unique (lib.concatMap (path: [ "/var/secrets" (dirOf path) ])
        (lib.filter (lib.hasPrefix "/var/secrets/") (lib.attrNames secrets))))
      ++ lib.optional auto.enable "d /var/lib/auto-rebuild 0755 root root -";
  };
}
