# Fresh install

Run `install.sh` from an existing NixOS system, as your normal user (not root). It uses `sudo`
where needed and asks on the terminal, so run it from a terminal. From the live ISO it also
partitions a disk and runs `nixos-install`; see [iso.md](iso.md).

```sh
# from a checkout
bash install.sh

# or without one; asks for the repo URL
curl -fsSL <url-to-install.sh> | bash
```

## What it does

1. **Repo.** Uses the checkout it runs from, or clones `REPO_URL` (or asks for it) into `~/Projects/.config/<repo>`.
2. **Host and theme.** Lists `hosts/*` and the themes in `theme/themes.toml` (via `lib/themes.nix`).
3. **Values.** Reads the username from `vars/vars.toml` ([vars.md](vars.md)).
4. **Unfree software.** Asks once, then edits the host's `default.nix` to match.
5. **Hardware and disks.** Scans the machine with nixos-facter into `hosts/<host>/facter.json`, and
   gives the boot partitions their fixed GPT names. No LUKS disables the encryption module. See
   [disks.md](disks.md).
6. **/etc/nixos.** Links it to the repo.
7. **Build.** Evaluates `<host>-<theme>`, builds it, and installs it for the next boot.
8. **Next steps.** Lists the host secrets it needs, and offers a reboot.

If something fails before step 7, the host's files are put back. The partition names stay; they are harmless.

## After the reboot

```sh
rebuild
```

`rebuild` sets up your GPG and SSH keys through `keys` (upload them to the git host it names),
asks for the host secrets, and switches to the new system. See [rebuild.md](rebuild.md).

## Re-running

Safe to run again. It reuses the saved vars and an existing repo, scans the hardware again, and
leaves partitions that already have their names alone.
