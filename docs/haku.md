# haku

The desktop shell (Quickshell), replacing waybar. Config: `dotfiles/quickshell/.config/quickshell/haku/`.
Hyprland binds live in `dotfiles/hyprland/.config/hypr/haku/data/binds.lua`, idle timeouts in
`dotfiles/hyprland/.config/hypr/hypridle.conf`.

`shell.qml` mounts the bar, lock screen, screensaver, dashboard, launcher, overview, clipboard,
notifications, recorder, screenshot overlay, wallpapers, AI panel, tray, devices, share picker,
layout switcher, hotkeys, power menu, close confirmation, polkit prompt and `askpass` card.

## Keybinds

| Bind               | Action                                    |
|--------------------|-------------------------------------------|
| `Super + Space`    | Launcher (apps and installed Steam games) |
| `Super + Tab`      | Overview                                  |
| `Super + D`        | Dashboard (`Super + Shift + D` opens tab 2) |
| `Super + V`        | Clipboard history                         |
| `Super + N`        | Notification center (`+ Shift` toggles DND) |
| `Super + W`        | Wallpaper picker                          |
| `Super + A`        | AI panel                                  |
| `Super + Shift + R`| Screen recorder                           |
| `Super + Alt + R`  | Save last 60 s instant replay             |
| `Super + Shift + S`| Area screenshot (`Print` / `Shift + Print`) |
| `Super + .` / `E`  | Charms / emoji picker                     |
| `Super + Y`        | Colour picker                             |
| `Super + T`        | Next layout for this workspace, with a picker |
| `Super + Shift + T`| OCR                                       |
| `Super + Alt + N`  | Night light (4000 K)                      |
| `Super + M`        | Mute / unmute every microphone (`mic-mute`; the mic key too), shown under the island |
| `Super + Alt + F`  | Hints on the bar, the island and its popup (see Hints) |
| `Super + Shift + P`| Command palette: the launcher's `>` mode    |
| `Super + Alt + L`  | Lock session                              |
| `Super + X`        | Power menu                                |
| `Super + /`        | Hotkeys cheat sheet                       |

`Super + T` sets the layout per workspace through a runtime workspace rule (`layout = ...`).
Master orientation (`layout_opts`) and column width in the picker are per workspace too. No
workspace rule takes a column width, so `haku/binds.lua` resizes a new column that opens focused on
that workspace; columns already there, and windows opened silently, keep their width. A Hyprland
reload, or anything that sets `general.layout`, puts every workspace back on the global settings.

## Hints

In the dashboard, or any drawer, while no text field has the keys, `F` labels everything
clickable, as Vimium does. Type a label to click it or put the cursor in that field. `Backspace`
undoes a letter and `Esc` cancels. Hints click with the left button only. Seek bars and sliders
get no hint.

The same drawers scroll as Vimium does: `j`/`k` (or the arrows) a step, `d`/`u` half a page,
`gg`/`G` to the top and bottom. Keys move the biggest scrollable area showing. A drawer that uses
one of these keys itself keeps it, and `Esc` reaches the drawer first, before it closes the drawer.

Clickable means a `MouseArea` with `cursorShape: Qt.PointingHandCursor`, a `TapHandler`, or an
editable text field (`widgets/Hints.qml`). A hinted click has no mouse event, so its handler gets
`null`: read the button with `m?.button`. Add `property bool hint: false` to a `MouseArea` to opt it
out, and set `hintable: false` on a `Panel` to turn hints and scrolling off.

`Super + Alt + F` puts the same labels on the focused screen's bar: the launcher button,
workspaces, the island and its popup (a notification's buttons and reply field), and the right-hand
pills. The bar takes the keyboard until a label is typed or `Esc` pressed (`Panels.hintBar()`, IPC
`hints bar`).

## Bar and island extras

- **Privacy pill** (`services/Privacy.qml`): a red mic, camera or screen glyph while an app is
  linked to a microphone, camera or the portal's screen stream; hover it for which apps. A muted mic
  that an app still listens to shows struck through, in yellow. cava and the rnnoise filter don't
  count.
- **Inline replies**: a notification that offers one (chat apps) gets a reply field in the island
  and in the notification center. Click it, type, `Enter` sends; the popup's timer waits while you
  type. The bar takes keys on a click only while such a popup is up.
- **Per-app output**: in the dashboard's mixer, each app's chip names the output it plays on; a click
  sends it to the next one (`pw-metadata <id> target.object`); back on the default output it follows
  the default again.
- **Cover tint**: the island's and dashboard's player views take their colour from the album art
  (`Media.tint`, from Quickshell's `ColorQuantizer`), and fall back to the accent.
- **Motion**: buttons and tiles ripple from the press (`widgets/Ripple.qml`); the island's pill and
  tongue spring, its content drops out of the notch, and hint labels pop in one after another.

## Wallpaper parallax and transitions

haku draws the wallpaper itself (`wallpapers/WallParallax.qml`, layer namespace `hakuwall`, over
hyprpaper): 6% larger than the screen, it slides with the monitor's workspace number, so going down
the workspaces drifts it up. Game mode drops it and hyprpaper shows. A change comes in either as the
slanted wipe or as a dissolve through noise with a glowing accent edge, picked at random
(`shaders/dissolve.frag`). The repo keeps no binaries, so `shaders/build.sh` compiles the shaders
into haku's Quickshell cache (`Quickshell.cachePath("shaders")`, with `nixpkgs#qt6.qtshadertools`) each time the
shell starts, rebuilding only what changed; until that finishes, only the wipe is used.

## Wallpaper picker

| Key       | Action                                                                      |
|-----------|-----------------------------------------------------------------------------|
| `Enter`   | Set it. On a Wallhaven result: download into `wallpapers/`, recolour, set    |
| `/`       | Search Wallhaven (empty for the month's top list); `Esc` back to your own   |
| `S`       | Save the original, uncoloured, in `~/Pictures/wallpapers`                   |
| `R`       | Random                                                                      |

`S` on a Wallhaven result keeps its file as Wallhaven serves it (a `.png` stays `.png`). On your own,
it copies the repo's file from `/etc/nixos/wallpapers/`. A file already there is left alone.

## Idle and lock

| Timeout | Action                                                 |
|---------|--------------------------------------------------------|
| 180 s   | Screensaver (drifting wallpapers under a clock)        |
| 300 s   | Lock (`haku` lock screen, falling back to `hyprlock`)  |
| 600 s   | Monitors off (DPMS)                                    |

## System tab, updates and askpass

- **Flake updates:** the System tab reads `flake.lock` and flags `nixpkgs` once it is 14+ days old.
  Its update button runs `rebuild --update` in a terminal: newer flake inputs and Neovim plugins,
  then the switch. Commit `flake.lock` and `rocks.toml` afterwards ([rebuild.md](rebuild.md)).
- **Rebuild diff:** after a new generation is switched to, `nix store diff-closures` summarizes what
  changed in a notification and on the System tab.
- **Password card:** `~/.local/bin/haku-askpass` routes `sudo -A` through haku's password card over a
  private `0600` FIFO in `$XDG_RUNTIME_DIR` (2-minute timeout). The dashboard rebuild uses it.

## Session restore

`Restore.qml` records open apps and their workspace IDs every minute (skipping games, shell
surfaces and helpers). On the first shell start of a Hyprland session, a notification offers to
relaunch them onto their previous workspaces.

## Persisted toggles

| Toggle         | State file      | Notes                                                               |
|----------------|-----------------|---------------------------------------------------------------------|
| Bluetooth      | `bluetooth.json`| Re-applied briefly after `bluetoothd` restarts (e.g. on rebuild)    |
| Game mode      | `gamemode.json` | Saves Hyprland animations/blur/shadow + DND; survives reloads       |
| Instant replay | `replay.json`   | On/off in the control center                                        |

## Gaming and Roblox

- **Instant replay:** while a game window is open, `gpu-screen-recorder` keeps the last 60 seconds
  of the game's monitor and audio in RAM (`-replay-storage ram`). `Super + Alt + R` saves it to
  `~/Videos/Replays` with a shutter sound via `~/.local/bin/replay-saved`.
- **Steam summaries:** closing a game triggers a notification with playtime, peak GPU temperature
  and peak VRAM (and saved replay count).
- **Roblox (`modules/nixos/desktop/gaming.nix`):**
  - **Sober** (player) is installed system-wide from Flathub by `flatpak-sober.service`.
  - **Vinegar** (Roblox Studio under Wine) and `roblox-studio-mcp` are in `environment.systemPackages`.
    Start Studio through Vinegar once so `StudioMCP.exe` exists, enable **Assistant → … → Manage MCP
    Servers → Enable Studio as MCP server**, then register it with:

    ```sh
    claude mcp add -s user Roblox_Studio -- roblox-studio-mcp
    ```

    Roblox Studio windows are excluded from game detection (no replay or session summary).
