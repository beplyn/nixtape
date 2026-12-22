{
  config,
  lib,
  ...
}:

# restic to a repository off this machine (B2, a Storage Box, S3...), the copy that survives
# fire and theft. Encrypted before it leaves; rebuild asks for the three secrets (docs/backups.md)
let
  cfg = config.offsite;
  secrets = "/var/secrets/offsite";
in
{
  options.offsite =
  {
    enable = lib.mkEnableOption "a daily encrypted restic backup off this machine";
    paths = lib.mkOption
    {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "What to back up.";
    };
  };

  config = lib.mkIf cfg.enable
  {
    rebuild.secrets =
    {
      "${secrets}/repository".description = "restic repository, e.g. s3:https://s3.eu-central-003.backblazeb2.com/<bucket>/hoststop or sftp:u123@u123.your-storagebox.de:/hoststop";
      "${secrets}/password".description = "restic repository password (keep a copy elsewhere: without it the backup is unreadable)";
      "${secrets}/env" =
      {
        description = "the storage's credentials, one VAR=value per line (B2/S3: AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY; empty for sftp)";
        file = true;
      };
    };

    services.restic.backups.offsite =
    {
      repositoryFile = "${secrets}/repository";
      passwordFile = "${secrets}/password";
      environmentFile = "${secrets}/env";
      initialize = true;
      inherit (cfg) paths;
      exclude = [ ".btrbk" "*.pre-subvol-*" ];
      timerConfig =
      {
        # after k3s-backup at 03:30
        OnCalendar = "*-*-* 05:00:00";
        Persistent = true;
        RandomizedDelaySec = "30m";
      };
      pruneOpts = [ "--keep-daily 7" "--keep-weekly 5" "--keep-monthly 12" ];
      # the repository's structure after each run, from the local cache (no download)
      checkOpts = [ "--with-cache" ];
    };

    systemd.services.restic-backups-offsite.unitConfig.OnFailure = config.k3s.onFailure;
  };
}
