# Dotfiles

NixOS builds the system and installs the programs. Their config is plain files in `dotfiles/`,
one GNU stow package per program, linked into `~`. The same files work on any Linux with Nix.

```
dotfiles/<package>/<path under ~>   a stow package (dotfiles/kitty/.config/kitty/kitty.conf)
dotfiles/install.sh                 puts it all in place, on NixOS or anything else
dotfiles/bin/.local/bin/theme       renders the templates for a colour scheme
theme/themes.toml                   the colour schemes (NixOS reads it too)
theme/schemes/                      their base16 files
theme/hosts.toml                    per-machine values, and which packages a machine stows
theme/copies/                       rendered files that are copied, not linked, on every run
theme/seeds/                        files copied once, then the program's own (Zen's containers)
theme/stylus/                       Stylus's style for sites Catppuccin doesn't cover
packages/                           Neovim's wrapper, the browsers, dotfiles-assets, haku-calendar,
                                    catppuccin-userstyles (Nix)
modules/nixos/user/                 the program list: users.users.<name>.packages
```

## Moving to another machine

```sh
git clone https://git.beplyn.dev/beplyn/nixtape.git ~/Projects/.config/nixtape
~/Projects/.config/nixtape/dotfiles/install.sh
```

Off NixOS, `install.sh` installs Nix if it's missing (it asks first), then adds `nixtape#desktop`
(or `#headless` with no graphical session, or pick with `--profile`) to your Nix profile. That's
the same program list NixOS installs. Then it:

1. renders the templates (`theme`),
2. moves anything in the way to `~/.dotfiles-backup/<time>/`; old Home Manager links into the
   store are just removed (`gc` deletes backups after 7 days, see [rebuild.md](rebuild.md)),
3. runs `stow --no-folding` for this machine's packages,
4. links the third-party assets (Sine, Millennium's theme and plugins) from `dotfiles-assets`
   in the profile, copies SpaceTheme, which `theme` writes into, and installs yazi's plugins
   (`ya pkg install`),
5. does the one-time setup Home Manager used to: LibreOffice defaults, Prism Launcher's update
   check off, arRPC's CS2 entry, the GTK settings in dconf,
6. enables every stowed user unit that has a `WantedBy`,
7. runs `theme` again in full: the copies, wallpapers, and running programs reloaded.

It's safe to run again. `--no-nix` skips step one (NixOS does that, and `rebuild` runs
`install.sh --no-nix --theme <theme>` after every switch). `--dry-run` shows what it would do.

## Themes

`theme <name>` renders every `*.tmpl` next to itself (`kitty.conf.tmpl` → `kitty.conf`) and
lists the outputs in `dotfiles/.gitignore`. `theme --list` shows the schemes, `theme` alone
re-renders the current one. Tokens:

| Token              | Value                                                          |
|--------------------|----------------------------------------------------------------|
| `@blue@`           | a colour, `#rrggbb`; any palette name or `base00`…`base0F`     |
| `@blue:hex@`       | other forms: `hex`, `HASH`, `HEX`, `rgb` (`r, g, b`), `rgbc`, `rgbf`, `dec` |
| `@scheme_base0D@`  | the scheme's own colour, before the primary replaces blue and purple |
| `@host@`, `@home@` | the machine's name and your home directory                     |
| `@kb_layout@`, `@laptop@`, `@mono@`, `@host_icon@` | from `theme/hosts.toml`         |
| `@glow0@`…`@glow12@` | shades climbing from dark to mid while the hue turns from the accent to its neighbour about 60° round (OKLCh, never yellow-green; the cooler hue sits at the dark end); `@glowink0@`… is background or foreground, whichever reads on that step |
| `@theme@`, `@scheme_name@`, `@scheme_author@` | the theme and its scheme             |

A token `theme` doesn't know stays as it is. Scripts read the colours from
`~/.config/theme/colors.sh` (`theme_accent=...`).

The papirus folder colour and the system (console, greeter, boot) still take the theme from the
NixOS build, so they follow on the next `rebuild <theme>`. Neovim is a template like the rest
(`nvim/.config/nvim/lua/host.lua.tmpl`); restart it to pick up a new theme ([neovim.md](neovim.md)).

## Website colours (Stylus)

Zen and LibreWolf get Stylus by policy (`packages/browsers.nix`). Every `theme` run writes all its
styles into `browser-extension-data/{7a7a4a92-…}/storage.js` in both profiles:

| Style | Where | From |
|-------|-------|------|
| Catppuccin's, one per site (~140) | the sites each one names | the `catppuccin-userstyles` input, compiled by `catppuccin-userstyles` with the palette in every flavour |
| Everywhere else | every URL none of them match | `theme/stylus/generic.css.tmpl` |

The compile takes a few seconds and is cached in `~/.cache/theme/userstyles/` per palette.
Catppuccin's colours come from the theme under their names (`mauve` is the accent,
`peach` orange, `teal` cyan; rosewater, flamingo and lavender are mixes), so their
`darken()` and `mix()` work on the theme's colours. The icon filters are solved for them too.

The generic style can't read a page's colours, so it does two things. It gives the theme's
colours to what a page leaves to the browser: scrollbars, selection, the caret, checkboxes.
It also swaps the palette in the dark modes of common site kits: Bootstrap, Docusaurus,
VitePress, Starlight, Material for MkDocs, Furo, pydata-sphinx, MediaWiki and Pico. A site
with no dark mode of its own stays light. Add a kit to the `.tmpl`.

`storage.js` only becomes Stylus's store because `dbInChromeStorage` is set in it and user.js
turns off `ExtensionStorageIDB`. Without that pref Stylus keeps styles in IndexedDB, and
nothing here reaches it.

## Per machine

`theme/hosts.toml` has a `[default]` section and one per host name. Scalar values become
template tokens. `[<host>.stow] packages = [...]` limits a machine to those packages; `["all"]`
is every directory in `dotfiles/`. Hyprland picks its monitors at runtime from
`hypr/haku/data/outputs/<hostname>.lua`; another machine gets every monitor at its preferred mode.

## Prompt

Starship, started by `fish/.config/fish/conf.d/starship.fish` and, for bash, `bash/.bashrc`; both
point `STARSHIP_CONFIG` at `starship/.config/starship/starship.toml` (rendered from its `.tmpl`). Without that, starship reads
its default `~/.config/starship.toml`, which isn't there, and shows its built-in prompt.

Two lines: a bar with shaded `░▒▓` fades for edges, a mirrored one with the clock on the right, the
command's time and exit code between them, then `❯`.

| Part        | Colour                                                                   |
|-------------|--------------------------------------------------------------------------|
| host        | `accent`, with the machine's `host_icon` from `theme/hosts.toml`         |
| path        | on `surface`, a `cyan` folder; the repo root bold, above it dimmer       |
| git         | a `green` branch; counts in `yellow` (changes), `green` (staged), `cyan` (ahead/behind), `maroon` (deleted, conflicts) |
| toolchains  | inside a project, each language in its own colour                         |
| clock       | `surface`, its icon on `accent`                                           |

Path, git and toolchains share the bar, split by thin rules, so any of them can drop out without
breaking it. Every colour is a theme token, so it follows `theme <name>`. After Starship Studio's
shading presets.

## yazi plugins

Nix installs yazi and what it calls (lazygit, ouch, glow, starship, wl-clipboard). The Lua
plugins are yazi's own: `yazi/.config/yazi/package.toml` pins each to a commit, and `install.sh`
runs `ya pkg install`.

| To                | Run                                                  |
|-------------------|------------------------------------------------------|
| add a plugin      | `ya pkg add <owner>/<repo>` or `yazi-rs/plugins:<name>`, then `require` it in `init.lua` if it has a `setup` |
| upgrade them all  | `ya pkg upgrade`, then commit `package.toml`         |
| remove one        | `ya pkg delete <use>`                                |

`package.toml` is a link into the repo, so `ya` writes its changes here.

`yazi/.config/yazi/plugins/` holds the two that `ya` can't keep: dedukun's relative-motions and
bookmarks still call `ya.mgr_emit`, gone since yazi 26; these copies call `ya.emit`. Back to
`package.toml` once upstream catches up.

| Key | Does |
|-----|------|
| `1`…`9` then a motion | vim counts: `3j`, `2l`, `5gg`; tabs are `[`/`]` or `3gt` |
| `b` / `'` / `B` | save a bookmark / jump (`''` is the last folder) / delete one |
| `g v` / `g D` | git's changed files / diff the selected with the hovered |
| `g t` | the trash, Nautilus's too (`~/.local/share/Trash`): restore or empty |

## Adding a program

1. Put its files under `dotfiles/<name>/` as they sit in `~`.
2. Anything theme-coloured: rename it to `*.tmpl` and use the tokens.
3. Add the program to `modules/nixos/user/default.nix` (`cli` for every machine, `desktop`
   otherwise).
4. Run `dotfiles/install.sh --no-nix` (or `rebuild`).

## Gotchas

| What | Why |
|------|-----|
| Equibop GUI settings don't stick | `~/.config/equibop/settings.json` and `settings/settings.json` are copies from `theme/copies/*.tmpl`, rewritten by every `theme` run. Change the `.tmpl`. |
| Websites keep the old theme's colours | The browser holds Stylus's storage in memory while it runs, and it writes the old copy back over the new one. Close the browser and run `theme` again. Edits made in Stylus's own editor are lost the same way on the next `theme`; change the `.tmpl` instead. |
| bat keeps an old theme's colours | bat reads themes from its cache, not `~/.config/bat/themes`. `theme` runs `bat cache --build`. |
| `rebuild --update` doesn't update Equicord | Nix only installs Equibop, which downloads Equicord once to `~/.config/equibop/sessionData/equicord.asar`. `autoUpdate` in `equibop-settings.json.tmpl` keeps it current; to fetch it again, quit Equibop and run `equibop --repair`. |
| Equibop plays a video's audio over a frozen thumbnail | HEVC needs VA-API, and Electron finds no `libva.so.2` on NixOS. The user module wraps Equibop with libva on `LD_LIBRARY_PATH`. |
| The language bar shows Go Template | GitHub and Forgejo count `*.tmpl` as Go Template. `.gitattributes` maps each to what it renders to; add a line for a new kind of code template. |
