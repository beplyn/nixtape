# Fresh install

`install.sh` puts a host on a machine. It runs in one of two places:

| Booted into                          | What it installs onto                                          |
|--------------------------------------|----------------------------------------------------------------|
| The NixOS installer (USB stick)      | A disk you pick, erased and partitioned, then `nixos-install`  |
| An installed NixOS                   | That system, built and set for the next boot                   |

Run it as a normal user from a terminal (on the installer, that's the `nixos` user). It uses `sudo`
where needed.

## A blank machine

1. Get the NixOS installer from [nixos.org/download](https://nixos.org/download) (minimal or
   graphical, either works) and write it to a stick:
   `sudo dd if=nixos-*.iso of=/dev/disk/by-id/usb-<stick> bs=4M status=progress oflag=sync`.
2. Boot the stick in **UEFI** mode. The script stops on a BIOS boot.
3. Connect to the network: a cable just works, Wi-Fi is `nmtui` (graphical installer: the network icon).
4. Run:

   ```sh
   curl -fsSL https://git.beplyn.dev/beplyn/nixtape/raw/branch/master/install.sh | bash
   ```

   It asks for the repo URL; `| bash -s -- --repo <url>` skips the question.

## What it does

All the questions come first. The disk isn't touched until the last confirmation.

1. **Checks.** A terminal, sudo, Nix; on the installer also UEFI, the network (cache.nixos.org)
   and RAM (under 4 GB gets a warning, since the installer's store is in RAM).
2. **Repo.** On the installer: a clone in `/tmp/nixtape-install`. On an installed NixOS: the checkout
   it runs from, copied or cloned into `~/Projects/.config/<repo>`.
3. **Host, theme, unfree software.** Picked from `hosts/*` and `lib/themes.nix`; the unfree answer is
   written to the host's `default.nix`. The user comes from `vars/vars.toml` ([vars.md](vars.md)).
4. **Disk.**
   - On the installer: pick the disk (not the stick), and whether to encrypt it with LUKS.
   - On an installed NixOS: the boot partitions get their GPT names (`disk-labels`, [disks.md](disks.md)).
5. **Hardware.** nixos-facter scans the machine into `hosts/<host>/facter.json`.
6. **Evaluation.** `<host>-<theme>` is evaluated in full. A broken host or setting stops the run
   here, with nothing changed. This also reads the host's binary caches, so chonktop's CachyOS kernel
   comes from its cache instead of being compiled.
7. **Last check.** A summary. On the installer you type the disk's name to erase it.
8. **Install.**
   - On the installer: 1 GiB EFI `nixtape-boot`, the rest `nixtape-crypt` or `nixtape-root`, ext4,
     mounted at `/mnt`. The repo is copied to the user's `~/Projects/.config/<repo>` on it and
     `/etc/nixos` links there. Then `nixos-install`, and a password for the user.
   - On an installed NixOS: `/etc/nixos` links to the checkout, then the host is built and set
     as the next boot.
9. **Next steps.** The host secrets `rebuild` will ask for, the repo's changes to commit, a reboot.

Every run is logged to `/tmp/nixtape-install-<time>.log`. From the installer, the log is copied to
`/var/log/nixtape-install.log` on the new system.

## When something fails

| What                         | What happens                                                        |
|------------------------------|---------------------------------------------------------------------|
| Before the last check        | The host's files are put back; nothing else was changed             |
| A clone, build or `nixos-install` | It offers to try again on the spot (a dropped network is the usual cause) |
| The run stopped anyway       | Run it again. A disk still mounted at `/mnt`, or one with nixtape partitions after the stick rebooted, is offered for reuse instead of being erased |

`--dry-run` asks the questions, scans and evaluates, then stops. It changes no disk, file or
system, so use it to check a host before the real run.

## After the reboot

```sh
rebuild
```

`rebuild` sets up your GPG and SSH keys through `keys` (upload them to the git host it names),
asks for the host secrets, and switches to the new system. See [rebuild.md](rebuild.md). Commit
the new `facter.json` and the host's `default.nix` once your keys are set up.
