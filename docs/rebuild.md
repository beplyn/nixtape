# Rebuilding

Two ways to apply the config. Both build `<host>-<theme>` from the flake.

| Way         | Runs on         | Source                                | Trigger                       |
|-------------|-----------------|---------------------------------------|-------------------------------|
| `rebuild`   | Any host        | `/etc/nixos`, your local checkout     | You run it                    |
| auto-rebuild | Hosts with `rebuild.auto.enable` (hoststop) | The pushed commit on the host's branch | Every 5 minutes |

## Manual: `rebuild`

```sh
rebuild                    # the shared theme
rebuild rose-pine          # another theme, shared with every machine
rebuild --local rose-pine  # another theme, on this machine only
rebuild --update           # also bump the flake inputs and Neovim's plugins, then commit them
```

Themes are listed in `theme/themes.toml`. Add or remove one there; the flake, completions, shell
shortcuts and `theme` follow.

### Shared theme

The theme lives in the signed `theme` tag on the remote, not in a commit. `rebuild <theme>`
moves the tag after a good switch, signed with this machine's GPG key. A plain `rebuild` fetches it
and builds that theme, or keeps the current one when the remote is unreachable or the tag names
no theme here. A new theme on hoststop restarts Forgejo, so both wait up to a minute for it.
`--local` neither reads nor moves the tag, and `--host` builds never move it.
Hoststop follows the tag on its own (see below). A `--local` theme there lasts until its next run.

Run as your user. It:

1. Runs `keys` when this machine's GPG or SSH key is missing, expired or revoked (see below).
2. Asks for any host secret in `rebuild.secrets` that is missing.
3. With a new theme, recolours a random wallpaper for GRUB and LUKS. The same theme keeps the
   last one, so the boot builds stay cached.
4. Stages new files where Nix reads them (`flake.nix`, `hosts`, `lib`, `modules`, `packages`,
   `scripts`, `theme`, `vars`, `bootwall`) with `git add --intent-to-add`. A stray file elsewhere
   never reaches the store. It commits nothing here.
5. Runs `nh os switch` for `<host>-<theme>`: the build as a tree, a diff of what changed
   (packages and versions), then the switch. `--update` updates `flake.lock` first.
6. Runs `dotfiles/install.sh --no-nix --theme <theme>`: restows the dotfiles and renders them in
   that theme (see [dotfiles.md](dotfiles.md)).
7. Desktops: makes Neovim's plugins match `rocks.toml`; `--update` bumps them to the newest
   first, except the pinned ones (git plugins, cord) ([neovim.md](neovim.md)). Then starts it once with every
   plugin loaded (`lua/check.lua`) and prints any config errors.
8. Restarts units that were waiting on a new secret.
9. With a new theme, a new desktop wallpaper in its colours (`wallpaper random`).

After a good switch, `--update` commits what it changed as `updated: flake (nixpkgs, stylix), nvim rocks`,
naming the inputs that moved, with each one's old and new date in the body
(`stylix: 2026.12.22 -> 2026.12.23`). The commit takes only `flake.lock` and `rocks.toml`; anything else you have
staged stays staged. It doesn't push, so `git show` and `git reset HEAD~` still work first. A
failed build or switch stops before the commit.

`rebuild --host <name> [theme]` builds another host's system here (`nh os build`), to check it
or warm the store, and stops there: it never switches this machine to it. Deploy by running
`rebuild` on that machine.

### Keys: `keys`

`keys` makes this machine's GPG signing key and SSH key when they're missing, replaces an
expired or revoked GPG key, and fixes an old SSH key's comment. If this machine has other secret
GPG signing keys of yours (an old host name or a duplicate), it offers to remove their secret
halves; the public keys stay so old signatures still verify. Upload what it prints to the git
host it names. `rebuild` runs it only when a key is missing or dead.

Use another checkout with `DOTFILES=/path/to/repo rebuild`. The default is wherever `/etc/nixos`
points.

## Automatic: hoststop

Config: `modules/nixos/base/rebuild/default.nix`. Enable with `rebuild.auto.enable = true`.

```sh
git push origin master
```

Every 5 minutes hoststop:

1. Asks the repo (`rebuild.auto.url`) for the newest commit on `rebuild.auto.branch` (default: `master`).
2. Reads the `theme` tag through Forgejo's API. A verified tag sets the theme; a missing,
   unverified or unknown one keeps the running theme.
3. Does nothing if that commit is already live in that theme, or already failed in it.
4. Asks Forgejo's API whether the commit's signature is verified: signed by any GPG or SSH key
   that some account there has added. An unsigned or unverified commit counts as failed.
5. Otherwise builds that exact commit, as `<host>-<theme>`, with `nixos-rebuild switch`. It never builds `/etc/nixos`, so
   local edits and untracked files on the host have no effect.
6. On a new theme, `dotfiles-theme` renders the dotfiles in it, from the checkout's templates (it doesn't
   pull them). Open shells keep the old prompt colours until `exec fish`. If it fails, the deploy still counts:
   `journalctl -u dotfiles-theme`.
7. Records the commit in `/var/lib/auto-rebuild/rev` on success, or the commit and theme in `failed`.

A failed build leaves the running system as it was. The unit fails once, which sends an ntfy
alert; later runs skip that commit in that theme and wait for the next push or theme. If the remote can't be reached
(network down, timeout), the unit fails and alerts, and the next run tries again.

### Commands

| I want to…               | Run                                                                 |
|--------------------------|---------------------------------------------------------------------|
| See the last run         | `journalctl -u auto-rebuild`                                        |
| See the live commit      | `cat /var/lib/auto-rebuild/rev`                                     |
| See the failed commit    | `cat /var/lib/auto-rebuild/failed`                                  |
| Retry the failed commit  | `sudo rm /var/lib/auto-rebuild/failed && sudo systemctl start auto-rebuild` |

### Requirements

- Only a commit (and theme tag) Forgejo verified is built, but whoever holds a verified key is root on that host.

## Scripts at a glance

| Script                                          | Purpose                                      |
|-------------------------------------------------|----------------------------------------------|
| `install.sh`                                    | First install, see [install.md](install.md)  |
| `modules/nixos/base/rebuild/rebuild.sh`         | `rebuild`: secrets, shared theme, switch     |
| `modules/nixos/base/rebuild/keys.sh`            | `keys`: this machine's GPG and SSH keys      |
| `modules/nixos/base/rebuild/common.sh`          | messages and hidden input for both           |
| `modules/nixos/base/rebuild/auto-rebuild.sh`    | Timer job on auto-rebuild hosts             |
| `modules/nixos/base/shell/garbage-collect.sh`   | `garbage-collect`, behind the `gc` abbr       |

## Cleaning up: `gc`

The fish abbr `gc` runs `garbage-collect`. It also makes the current system the boot default
(dropping deleted generations from the menu), and ends with what each step freed and the total.

| Step       | Deletes                                                             |
|------------|---------------------------------------------------------------------|
| nix        | Every profile's generations older than 7 days, then the store (`nh clean all`); dev-shell and `result` roots stay |
| boot       | Nothing: `switch-to-configuration boot`                             |
| journal    | Journal entries older than 7 days                                   |
| temp       | `/tmp` and `/var/tmp` entries with nothing changed in 24 hours, any owner |
| coredumps  | `/var/lib/systemd/coredump`                                         |
| thumbnails | `~/.cache/thumbnails`                                               |
| cache      | `~/.cache` entries with nothing changed in 7 days, except wallpapers |
| dotfiles   | `~/.dotfiles-backup` entries older than 7 days                      |
| trash      | Files trashed more than 7 days ago                                  |
| logs       | `*.log` in `~/.local/state` not written to for 7 days               |
| npm        | npm's download cache, `~/.npm/_cacache`                             |
| docker     | Untagged images; tagged ones, containers and volumes stay           |

The nix step takes longest: it lists the old generations, counts store paths as they go, then checks
deduplicated files, which is silent and can take minutes on hoststop.

The temp step also keeps whatever is in use: entries a process has open, runs in or has as its
`TMPDIR` (read from `/proc`), Claude Code's `claude-*` folders while a session runs, anything holding a socket (tmux, kdeconnect, X11), and services' `systemd-private-*`.
