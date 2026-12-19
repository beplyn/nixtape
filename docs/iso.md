# Live ISO

A bootable USB stick with the desktop on it: Hyprland, the haku shell and the theme, on no particular
machine. It runs from the stick, and `install.sh` puts any host (chonktop, larptop, hoststop or a new
one) onto a disk from it.

| What        | Where                                                                   |
|-------------|-------------------------------------------------------------------------|
| The config  | `iso/default.nix`, built through `lib/mkHost.nix` like a host           |
| Build it    | `nix build .#iso` (gruvbox) or `.#iso-<theme>`; the file is in `result/iso/` |
| Releases    | Monday and Thursday at 04:30 UTC, on Forgejo and the GitHub mirror      |
| The release | `.forgejo/workflows/iso.yml`, on hoststop's runner                      |

## Using it

1. Download the newest `Live ISO` release. If it comes in parts, join them:
   `cat nixtape-live-*.iso.part* > nixtape-live.iso`. Check it with `sha256sum -c SHA256SUMS`.
2. Write it to a stick: `sudo dd if=nixtape-live.iso of=/dev/sdX bs=4M status=progress oflag=sync`.
3. Boot it. It logs you in on its own; the password is empty, and `sudo` asks for none.
4. Connect to the network (the tray), open a terminal and run:

   ```sh
   bash ~/Projects/.config/nixtape/install.sh
   ```

On the live ISO, `install.sh` does more than on an installed NixOS ([install.md](install.md)):

| Step         | What happens                                                                  |
|--------------|-------------------------------------------------------------------------------|
| Disk         | Lists the disks (not the stick). You type the disk's name to erase it.        |
| Encryption   | Asks whether to use LUKS, then asks for the passphrase.                        |
| Partitions   | A 1 GiB EFI partition `nixtape-boot`, the rest `nixtape-crypt` or `nixtape-root` ([disks.md](disks.md)). Formatted ext4 and mounted at `/mnt` |
| Repo         | A fresh clone of `repo` from `vars/vars.toml` onto the new disk. With no network, it uses the ISO's own copy, which has no git history. |
| Host, theme  | Same as on an installed system: hardware scan, unfree question               |
| Install      | `nixos-install --flake`, then asks for your user's password                   |

After the reboot, log in and run `rebuild`. It sets up your keys and secrets, and stows the dotfiles.

The ISO leaves out unfree software, so it can be shared. `install.sh` asks about unfree software again
for the host it installs. To stay a few GB, it also leaves out the toolchains, Neovim's language
servers (it has plain Neovim), LibreOffice, Telegram, Proton Mail and the VM tools
(`userPackagesLean`). The installed host gets them all.

## The releases

`.forgejo/workflows/iso.yml` runs on a schedule and from the Actions tab (**Run workflow**). It:

1. builds `.#iso` on hoststop, with hoststop's Nix store, so unchanged parts aren't rebuilt;
2. creates the release `iso-<date>` on Forgejo. It goes straight to forgejo's NodePort, so the 100 MB
   proxy limit doesn't apply. An ISO over 2 GiB (GitHub's limit per file) is cut into 1.9 GiB parts;
3. creates the same release, with the same tag on the same commit, on the GitHub mirror;
4. keeps the newest 4 ISO releases on each side (`KEEP` in the workflow) and deletes the older ones
   with their tags.

### One-time setup

1. **Runner.** In Forgejo, go to Site administration > Actions > Runners > **Create new runner**. Put
   the UUID in `forgejoRunner.uuid` in `hosts/hoststop/default.nix`, then commit and push. On
   hoststop, run `rebuild`; it asks for the token. The runner stays off while the UUID is empty.
2. **GitHub.** Make a fine-grained token on GitHub for the mirror repo only, with
   *Contents: read and write*. In the Forgejo repo, go to Settings > Actions:
   - Secrets: `GH_RELEASE_TOKEN` = the token.
   - Variables: `MIRROR_REPO` = `owner/name` of the GitHub repo.

   Without `MIRROR_REPO`, the GitHub step is skipped.
3. **Forgejo token (only if needed).** The job uses the run's own token to create the Forgejo release.
   If Forgejo refuses it, add a secret `FORGEJO_TOKEN`: a token of yours with repository read and
   write.

The runner (`modules/nixos/services/forgejo-runner.nix`) runs jobs straight on hoststop with the label
`hoststop`, so `runs-on: hoststop` jobs get its `nix`, `git`, `curl`, `jq` and `gh`.
