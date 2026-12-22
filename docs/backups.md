# Backups

Config: `hosts/hoststop/storage.nix` (btrbk), `modules/nixos/services/k3s/backup/` (app state) and
`modules/nixos/services/offsite.nix` (restic).

| Job            | When   | What                                                                            | Where                          | Kept                          |
|----------------|--------|---------------------------------------------------------------------------------|--------------------------------|-------------------------------|
| **btrbk-tank** | Daily  | Snapshots of everything on tank                                                 | `/srv/tank/.btrbk`             | 14 days                       |
|                |        | …sent to the backup disk                                                        | `/srv/backup/tank`             | 14 daily, 8 weekly, 6 monthly |
| **k3s-backup** | 03:30  | App data, databases, the cluster and its Secrets (incl. the sealed-secrets key) | `/srv/backup/k3s-state/<date>` | 14 days                       |

- A failed backup sends an alert to ntfy.
- Deleted video still takes space on the backup disk for 6 months.
- btrbk and k3s-backup stay on this machine; only **offsite** survives fire or theft.

## Offsite (restic)

Daily at 05:00, encrypted before upload: the k3s-state backups and tank's `photos`, `documents`,
`notes` and `sync` (`offsite.paths` in `hosts/hoststop/default.nix`). Kept 7 daily, 5 weekly, 12 monthly.

1. Make a bucket (Backblaze B2, ~$6/TB a month) or a Hetzner Storage Box (SFTP).
2. Write the credentials to a local file, e.g. `AWS_ACCESS_KEY_ID=…` and `AWS_SECRET_ACCESS_KEY=…` for B2
   (an empty file for SFTP; root's SSH key must be on the box).
3. Run `rebuild`: it asks for the repository URL, a password, and that file.
4. Start it once: `sudo systemctl start --no-block restic-backups-offsite`, then watch
   `journalctl -fu restic-backups-offsite`.

**Keep the password somewhere else too** (Vaultwarden is fine): without it the backup is unreadable.

| I want to…      | Run                                                                     |
|-----------------|-------------------------------------------------------------------------|
| List snapshots  | `sudo restic-offsite snapshots`                                         |
| Restore a path  | `sudo restic-offsite restore latest --target /tmp/r --include <path>`   |
- Beszel and Scrutiny run on the host, not k3s, and aren't backed up: their data is regenerable.

## Tank's dirs must be subvolumes

btrbk snapshots only subvolumes: `music`, `video`, `photos`, `documents`, `notes`, `books`, `comics`
and `sync` on tank. Apps create them as subvolumes, but a dir that already existed (copied over from
another disk) stays a plain one, and btrbk-tank then fails with "not btrfs subvolumes".

| I want to…                  | Run                              |
|-----------------------------|----------------------------------|
| See which dirs are plain    | `sudo tank-subvols`              |
| Convert them                | `sudo tank-subvols --apply`      |
| Back up right after         | `sudo systemctl start btrbk-tank` |

- It copies each dir into a new subvolume with reflinks, so it takes no extra space, but it walks
  every file: expect minutes for a big library, with no output while a dir copies.
- Ctrl-C is safe. The dir being copied stays as it was, and a rerun picks up where it stopped.
- The old dir stays as `<dir>.pre-subvol-<date>`, and the apps mounting it restart. Once they look
  right, delete the old copies with the `rm` lines it prints.
- Anything written to a dir while it's copying lands in the old copy, so run it while nothing
  is being imported.
