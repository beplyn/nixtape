# Repo layout

```
flake.nix            inputs, one nixosConfiguration per <host>-<theme>, packages for nix profile
install.sh           first install (see install.md)
lib/                 mkHost.nix (builds a host), subst.nix (@name@ templating)
hosts/<host>/        one directory per machine: default.nix, hardware.nix, facter.json, network, storage
modules/
  nixos/             system modules: base, desktop, security, services (k3s, pelican, ...), user
  theme/             palette, stylix, wallpaper
packages/            Neovim (wrapper; config in dotfiles/nvim), the browsers, dotfiles-assets, haku-calendar
dotfiles/            the programs' config, one stow package each (see dotfiles.md)
theme/               colour schemes, per-machine values, copied templates (see dotfiles.md)
wallpapers/          the wallpapers, recoloured per theme by `theme`
scripts/             wireguard key helpers, hardware-report and disk-labels (disks.md); dotfiles/ helpers
vars/                vars.toml: username, domain, LAN, keys (see vars.md)
docs/                these guides
```

## How hosts are built

`flake.nix` lists the directories in `hosts/` and the themes from `lib/themes.nix` (`theme/themes.toml`). Every combination becomes a
`nixosConfigurations.<host>-<theme>`, so adding a host or a theme is a directory or a list entry.

`lib/mkHost.nix` gives every module the same arguments from the vars file (`username`, `email`,
`domain`, `repo`, `lan`, `wgKeys`) and the host name, theme and `headless` flag.

The checkout lives in `~/Projects/.config/nixtape` and `/etc/nixos` links to it.

## NUR

The [Nix User Repository](https://github.com/nix-community/NUR) is an input on every host, through
its overlay in `lib/mkHost.nix`. Its packages are `pkgs.nur.repos.<owner>.<package>`; find them at
[nur.nix-community.org](https://nur.nix-community.org/). Nothing is fetched until a host uses one.

| Want                | Do                                                                 |
|---------------------|--------------------------------------------------------------------|
| Install a package   | `pkgs.nur.repos.<owner>.<package>` in a package list               |
| A newer NUR index   | `nix flake update nur` (`flake update` takes it along with the rest) |

NUR packages are built by their owners, not reviewed by nixpkgs, and most aren't in the binary
cache, so they may build locally.

## Adaptive options

Modules read values from options, not hardcoded names. The main ones:

| Option                    | Set in                        | Used for                                          |
|---------------------------|-------------------------------|---------------------------------------------------|
| `proxy.domain`            | `hosts/hoststop/default.nix`    | Every public hostname (`<name>.<domain>`)         |
| `proxy.hosts.<name>`      | Modules (for example pelican) | An nginx vhost, with its own TLS and auth        |
| `k3s.apps`                | `hosts/hoststop/default.nix`    | Which apps from `apps.nix` run                    |
| `k3s.storage.*`           | `hosts/hoststop/storage.nix`    | Mount points for the app data disks              |
| `k3s.lanAddress`          | `hosts/hoststop/default.nix`    | AdGuard's LAN DNS mapping                        |
| `rebuild.secrets.<path>`  | Any module                    | A root-only file that `rebuild` asks for          |
| `rebuild.auto.*`          | `hosts/hoststop/default.nix`    | Auto-rebuild URL, branch and interval             |
| `wireguard.peers`         | `hosts/<host>/default.nix`    | WireGuard peers; empty keys are left out         |
| `ntfy.enable`             | `hosts/<host>/default.nix`    | hoststop's alerts as desktop notifications       |
| `pelican.enable`          | `hosts/hoststop/default.nix`    | Wings, mc-router and the Minecraft sync          |
| `hosts/<name>/meta.nix`   | Per host                      | `headless` (no GUI)                               |

## Adding a host

1. `mkdir hosts/<name>` with a `default.nix` that sets `networking.hostName`. Add a `meta.nix` only if it
   is headless; the flake and install script read it, nothing else needs edits. Per-machine dotfiles
   values go in `theme/hosts.toml`.
2. Run `install.sh` on the machine and pick the new host. It writes `facter.json` and names the boot
   partitions ([disks.md](disks.md)). Hand-written hardware settings go in `hardware.nix`.

## Adding a k3s app

1. Add its manifest to `modules/nixos/services/k3s/manifests/<app>.yaml`.
2. Add an entry to `apps` in `modules/nixos/services/k3s/apps.nix` (subdomain, port, secrets, dirs).
3. Add the name to `k3s.apps` in `hosts/hoststop/default.nix`.
4. If it uses Pocket ID, see [pocket-id.md](pocket-id.md).
