# Disks

## Boot partitions and hardware (every host)

No host has a generated `hardware.nix` and no config holds a disk UUID. Two things replace them:

- **Hardware.** `hosts/<host>/facter.json` is a [nixos-facter](https://github.com/nix-community/nixos-facter)
  scan of the machine. nixpkgs' `hardware.facter` picks the initrd storage drivers, microcode, KVM,
  GPU modules and firmware from it (`lib/mkHost.nix`). Serial numbers, UUIDs and MACs are taken out
  before it is written, since it is committed. A host without one gets every boot driver and both
  microcodes, like the installer ISO, so it still boots.
- **Disks.** `/` and `/boot` are mounted by fixed GPT partition names (`modules/nixos/base/disks.nix`):

| GPT name        | Partition                        | Mounted as                                |
|-----------------|----------------------------------|-------------------------------------------|
| `nixtape-boot`  | the EFI partition                | `/boot`                                   |
| `nixtape-crypt` | the LUKS container (encrypted)   | opened as `cryptroot`, mounted at `/`     |
| `nixtape-root`  | the root partition (unencrypted) | `/`                                       |

`install.sh` does both: it runs `scripts/hardware-report` and `disk-labels`. Renaming a partition
only changes its GPT name; the data, filesystem and UUIDs stay the same.

| After                                  | Run                                                    |
|----------------------------------------|--------------------------------------------------------|
| Reformatting or replacing the OS disk  | `sudo disk-labels`, then `rebuild`                     |
| Swapping hardware (GPU, NVMe, board)   | `scripts/hardware-report`, then `rebuild`              |
| Checking the names                     | `sudo disk-labels --check`                             |

`disk-labels` is on the PATH once a system with this module is running. Before that (the first
migration, or a fresh install), run the repo's copy: `sudo scripts/disk-labels`.

Every switch and boot install checks that these names exist first (`system.preSwitchChecks`), so a
missing name stops `rebuild` and auto-rebuild with a message. The machine keeps booting the current
system. A root filesystem other than ext4 is `disks.rootFsType`. A different layout (LVM,
several LUKS devices, MBR) sets `fileSystems` in the host's `default.nix`.

## Data disks (hoststop)

Config: `hosts/hoststop/storage.nix`.

| Disk               | Label     | Mount          | Holds                                                      |
|--------------------|-----------|----------------|------------------------------------------------------------|
| Kingston 480G SSD  | (system)  | `/`            | OS, k3s, app data and databases (`/srv/apps`)              |
| WD Green 120G SSD  | `cache`   | `/srv/cache`   | Thumbnails, metadata, ML models (regenerable)              |
| Barracuda 2T HDD   | `scratch` | `/srv/scratch` | Transcodes (throwaway)                                     |
| ST6000NM0034 6T    | `tank`    | `/srv/tank`    | Your files: music, video, photos, docs, notes, books, sync |
| ST6000NM0034 6T    | `backup`  | `/srv/backup`  | Backups of tank and k3s                                    |

- Disks are mounted by label, so `sdX` names changing doesn't matter.
- Every disk but the system SSD can be missing: hoststop still boots, and the apps that need it
  fail instead of filling the system SSD.
- `tank` and `backup` are btrfs and are scrubbed monthly. If a file rots on one, the good copy is
  on the other.

## First-time format

**This erases the disks.** Run `rebuild` on hoststop first; it's safe before the disks are formatted.

Find the disks. The two 6T ones look the same, so tell them apart by serial:

```sh
lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,LABEL
```

Then, using the `/dev/disk/by-id/` paths for the 6T disks:

```sh
sudo wipefs -a /dev/disk/by-id/<tank-disk> /dev/disk/by-id/<backup-disk> /dev/sdb /dev/sda
sudo mkfs.btrfs -L tank   -d single -m dup /dev/disk/by-id/<tank-disk>
sudo mkfs.btrfs -L backup -d single -m dup /dev/disk/by-id/<backup-disk>
sudo mkfs.ext4  -L cache   /dev/sdb
sudo mkfs.ext4  -L scratch /dev/sda
sudo systemctl start srv-tank.mount srv-backup.mount srv-cache.mount srv-scratch.mount
sudo systemctl restart k3s-app-dirs
```

The apps start on their own a moment later.

## Splitting an old two-disk raid1 `tank`

Only if `tank` is still a raid1 pair with data on it. This keeps the data:

```sh
sudo btrfs balance start -dconvert=single -mconvert=dup /srv/tank
sudo btrfs device remove /dev/disk/by-id/<backup-disk> /srv/tank
sudo mkfs.btrfs -f -L backup -d single -m dup /dev/disk/by-id/<backup-disk>
```
