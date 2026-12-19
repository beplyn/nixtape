<p align="center">
  <img src="docs/assets/nixtape.svg" width="128" alt="nixtape logo: a cassette tape with snowflake reels">
</p>

<h1 align="center">nixtape</h1>

<p align="center">
  One flake for my desktop, laptop and home server. One colour scheme on everything.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/NixOS-unstable-cba6f7?style=flat-square&logo=nixos&logoColor=cba6f7&labelColor=313244" alt="NixOS unstable">
  <img src="https://img.shields.io/badge/Hyprland-haku_shell-cba6f7?style=flat-square&logo=hyprland&logoColor=cba6f7&labelColor=313244" alt="Hyprland with the haku shell">
  <img src="https://img.shields.io/badge/k3s-53_apps-cba6f7?style=flat-square&logo=k3s&logoColor=cba6f7&labelColor=313244" alt="k3s, 53 apps">
  <img src="https://img.shields.io/badge/themes-30-cba6f7?style=flat-square&labelColor=313244" alt="30 themes">
  <img src="https://img.shields.io/badge/licence-MIT-cba6f7?style=flat-square&labelColor=313244" alt="MIT licence">
</p>

![The haku dashboard on Hyprland: clock, weather, media, to-dos and quick toggles](docs/screenshots/dashboard.webp)

## Highlights

- **Three machines, one flake.** Every host and theme pair is a flake output, `<host>-<theme>`.
  Adding a host is a directory, adding a theme is a line.
- **haku, my own desktop shell.** Built on Quickshell for Hyprland: bar, launcher, overview,
  dashboard, notifications, clipboard, screen recorder, lock screen and more ([haku.md](docs/haku.md)).
- **One theme on everything.** 30 base16 schemes colour every app: Stylix for the system,
  `theme` for the dotfiles, even the wallpapers. `rebuild <theme>` switches every machine.
- **Dotfiles that leave with you.** Plain files stowed into `~`, so they work on any Linux with
  `dotfiles/install.sh` ([dotfiles.md](docs/dotfiles.md)).
- **A homelab in the same repo.** hoststop runs 53 apps on k3s behind nginx and Cloudflare,
  with Pocket ID single sign-on, ntfy alerts and btrbk backups ([apps.md](docs/apps.md)).
- **Deploys by `git push`.** hoststop rebuilds itself from `master` within 5 minutes, and only
  from signed commits ([rebuild.md](docs/rebuild.md)).

## Hosts

| Host         | Machine     | Runs                                              |
|--------------|-------------|---------------------------------------------------|
| **chonktop** | desktop     | Hyprland, haku, gaming                            |
| **larptop**  | laptop      | Hyprland, haku                                    |
| **hoststop** | home server | headless: k3s apps, auto-rebuild ([hoststop.md](docs/hoststop.md)) |

## Quick start

```sh
bash install.sh            # fresh machine: pick host and theme, build
rebuild                    # apply the config with the shared theme
rebuild rose-pine          # switch theme on every machine
rebuild --update           # bump flake inputs and Neovim plugins, then commit them
```

The full walkthrough is in [install.md](docs/install.md). For a blank machine, boot the live ISO
from the releases (built every Monday and Thursday) and run `install.sh` from it ([iso.md](docs/iso.md)).

## Themes

Catppuccin Mocha in 15 accents (`catppuccin` and `catppuccin-<accent>`), plus ayu-dark, dracula,
everforest, gruvbox, gruvbox-soft, kanagawa, material, monokai, nord, onedark, oxocarbon-dark,
rose-pine, rose-pine-moon, tokyo-night and tomorrow-night. Each is one entry in
[theme/themes.toml](theme/themes.toml): a base16 scheme, and optionally a primary colour that
replaces blue and the accent.

<details>
<summary>All 30 themes</summary>

| Theme                | Base16 scheme          | Primary |
|----------------------|------------------------|---------|
| catppuccin           | catppuccin-mocha       |         |
| catppuccin-blue      | catppuccin-mocha       | 89b4fa  |
| catppuccin-flamingo  | catppuccin-mocha       | f2cdcd  |
| catppuccin-green     | catppuccin-mocha       | a6e3a1  |
| catppuccin-lavender  | catppuccin-mocha       | b4befe  |
| catppuccin-maroon    | catppuccin-mocha       | eba0ac  |
| catppuccin-mauve     | catppuccin-mocha       | cba6f7  |
| catppuccin-peach     | catppuccin-mocha       | fab387  |
| catppuccin-pink      | catppuccin-mocha       | f5c2e7  |
| catppuccin-red       | catppuccin-mocha       | f38ba8  |
| catppuccin-rosewater | catppuccin-mocha       | f5e0dc  |
| catppuccin-sapphire  | catppuccin-mocha       | 74c7ec  |
| catppuccin-sky       | catppuccin-mocha       | 89dceb  |
| catppuccin-teal      | catppuccin-mocha       | 94e2d5  |
| catppuccin-yellow    | catppuccin-mocha       | f9e2af  |
| ayu-dark             | ayu-dark               |         |
| dracula              | dracula                |         |
| everforest           | everforest-dark-hard   |         |
| gruvbox              | gruvbox-dark-hard      | fe8019  |
| gruvbox-soft         | gruvbox-dark-soft      | fe8019  |
| kanagawa             | kanagawa               |         |
| material             | material               |         |
| monokai              | monokai                |         |
| nord                 | nord                   |         |
| onedark              | onedark                |         |
| oxocarbon-dark       | oxocarbon-dark         |         |
| rose-pine            | rose-pine              |         |
| rose-pine-moon       | rose-pine-moon         |         |
| tokyo-night          | tokyo-night-dark       |         |
| tomorrow-night       | tomorrow-night         |         |

</details>

## Layout

```
flake.nix      one nixosConfiguration per <host>-<theme>
hosts/         one directory per machine
modules/       system modules (base, desktop, security, services) and theming
dotfiles/      every program's config, one stow package each
theme/         colour schemes and templates
packages/      Neovim, the browsers, haku helpers
docs/          the guides
```

More in [layout.md](docs/layout.md).

## Guides

| Start here                          | Then                                              |
|-------------------------------------|---------------------------------------------------|
| [install.md](docs/install.md)       | [rebuild.md](docs/rebuild.md): manual and auto-rebuild |
| [layout.md](docs/layout.md)         | [secrets.md](docs/secrets.md), [vars.md](docs/vars.md): your values, kept out of the repo |
| [haku.md](docs/haku.md)             | [apps.md](docs/apps.md): every k3s app and its first login |

Every guide is listed in [docs/README.md](docs/README.md).

## Licence

[MIT](LICENSE)
