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
rebuild --update           # also bump the flake inputs and Neovim's plugins
```

Themes are listed in `theme/themes.toml`. Add or remove one there; the flake, completions, shell
shortcuts and `theme` follow.

### Shared theme

The theme lives in the signed `theme` tag on the remote, not in a commit. `rebuild <theme>`
moves the tag after a good switch, signed with this machine's GPG key. A plain `rebuild` fetches it
and builds that theme, or keeps the current one when the remote is unreachable or the tag names
no theme here. `--local` neither reads nor moves the tag, and `--host` builds never move it.
Hoststop follows the tag on its own (see below). A `--local` theme there lasts until its next run.

Run as your user. It:

1. Creates your GPG and SSH keys if missing. If this machine has other secret GPG signing keys of
   yours (an old host name or a duplicate), offers to remove their secret halves while keeping the
   public keys so old signatures still verify.
2. Asks for any host secret in `rebuild.secrets` that is missing.
3. Stages new files (`git add --intent-to-add`); it never commits.
4. Runs `nh os switch` for `<host>-<theme>`: the build as a tree, a diff of what changed
   (packages and versions), then the switch. `--update` updates `flake.lock` first.
5. Runs `dotfiles/install.sh --no-nix --theme <theme>`: restows the dotfiles and renders them in
   that theme (see [dotfiles.md](dotfiles.md)).
6. Desktops: makes Neovim's plugins match `rocks.toml`; `--update` bumps them to the newest
   first, breaking ones included ([neovim.md](neovim.md)).
7. Restarts units that were waiting on a new secret.

`--update` never commits: it lists the changed `flake.lock` and `rocks.toml` for you to review
and commit.

Build another host from this machine with `rebuild --host <name> [theme]`. The keys, secrets and vars
prompts still belong to this machine; only the flake target changes.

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
6. Records the commit in `/var/lib/auto-rebuild/rev` on success, or the commit and theme in `failed`.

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
| `modules/nixos/base/rebuild/rebuild.sh`         | `rebuild`: keys, secrets, shared theme, switch |
| `modules/nixos/base/rebuild/auto-rebuild.sh`    | Timer job on auto-rebuild hosts             |
| `modules/nixos/base/shell/garbage-collect.sh`   | `garbage-collect`, behind the `gc` abbr       |

## Cleaning up: `gc`

The fish abbr `gc` runs `garbage-collect`. It also makes the current system the boot default
(dropping deleted generations from the menu), and ends with what each step freed and the total.

| Step       | Deletes                                                             |
|------------|---------------------------------------------------------------------|
| nix        | Generations and store paths older than 14 days                      |
| boot       | Nothing: `switch-to-configuration boot`                             |
| journal    | Journal entries older than 14 days                                  |
| temp       | All of `/tmp` and `/var/tmp`, any owner or age                      |
| coredumps  | `/var/lib/systemd/coredump`                                         |
| thumbnails | `~/.cache/thumbnails`                                               |
| cache      | `~/.cache` entries untouched for 30 days                            |

The temp step keeps whatever is in use: entries a process has open or runs in (read from
`/proc`), anything holding a socket (tmux, kdeconnect, X11), and services' `systemd-private-*`.
