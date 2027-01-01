# Apps

All apps live at `https://<subdomain>.<domain>`. Defined in `modules/nixos/services/k3s/apps.nix`,
with manifests in `modules/nixos/services/k3s/manifests/`. Enable one by adding its name to
`k3s.apps` in `hosts/hoststop/default.nix`.

Remove one by taking it out of `k3s.apps`. On the next switch, `k3s-prune-manifests` deletes the
app's k3s AddOn and its manifest link, which stops it. Its namespace stays, so delete that by hand
(`kubectl delete namespace <app>`). Its data on disk is never touched.

## Updates

Each manifest pins its image to a version and digest (`postgres:18.7-alpine@sha256:…`). Renovate
bumps those pins in git, and auto-rebuild deploys them; see [renovate.md](renovate.md). A few images
have no version tags, so they stay on `latest`, `v2` or `unstable` with a digest: SilverBullet,
SearXNG, Excalidraw and Jellyfin Vue. Renovate moves their digests.

`k3s-image-update` (`k3s.imageUpdate.enable`, off on hoststop) is the older way: it re-pulls each
running tag at 03:00 and restarts what moved. It skips images pinned by digest.

Pinned on purpose: Immich's Postgres (its vector extensions upgrade by hand), and every database's
major version.

## Alerts

ntfy denies anonymous access. Its users, tokens and rights are set in `manifests/ntfy.yaml`:

| User       | On `alerts` | Used by                                                          |
|------------|-------------|------------------------------------------------------------------|
| `admin`    | Everything  | You: the phone app and the web app                               |
| `hoststop` | Publish     | Failed host jobs (`k3s.onFailure`) and Gatus                     |
| `desktop`  | Read        | `ntfy.enable` on a desktop (`modules/nixos/desktop/ntfy`)        |

- **Gatus** alerts after 5 failed checks in a row (2 for Public), and again once the app is back. A new
  endpoint needs its own `alerts: [{ type: ntfy }]`. ntfy has none, as it couldn't send it. With a
  `[STATUS] < 500` condition, add `[CONNECTED] == true`: an unreachable app has status 0.
- **Desktops** show each message as a notification. After being off they catch up on what ntfy still
  keeps (12 hours). `rebuild` asks for the token; read it on hoststop with:

  ```sh
  sudo k3s kubectl -n ntfy get secret ntfy -o jsonpath='{.data.DESKTOP_TOKEN}' | base64 -d
  ```

## Login types

- **Tinyauth:** the passkey gate in front of the app (`auth = true` in `apps.nix`).
- **Pocket ID:** the app's "log in with Pocket ID" button; `k3s-oidc-sync` makes the client. See [pocket-id.md](pocket-id.md).
- **Own:** the app's own username and password.
- **None:** no login.

## Apps

| App               | Subdomain | Login                       | First time                                                                                  |
|-------------------|-----------|-----------------------------|---------------------------------------------------------------------------------------------|
| Glance            | `home`    | Tinyauth                    | Tiles and their groups are in `k3s/glance-tiles.nix`; an app without one shows under "New" on Home |
| Gatus             | `status`  | Tinyauth                    |                                                                                             |
| SilverBullet      | `notes`   | Tinyauth                    | Pages are `.md` files in `/srv/tank/notes`                                                  |
| Stirling PDF      | `pdf`     | Tinyauth                    |                                                                                             |
| FileBrowser       | `files`   | Tinyauth                    | Shows tank, except photos                                                                   |
| SearXNG           | `search`  | Tinyauth                    | Browser search engine: `https://search.<domain>/search?q=%s`                                |
| n8n               | `flow`    | Own                         | Create the owner account. `/webhook/` and `/form/` are public                               |
| changedetection   | `watch`   | Tinyauth                    | Notify with `ntfys://ntfy.<domain>/<topic>`                                                 |
| Mealie            | `recipes` | Tinyauth, Pocket ID         | Log in as `changeme@example.com` / `MyPassword`, change both (email to your Pocket ID one)  |
| Excalidraw        | `draw`    | Tinyauth                    |                                                                                             |
| Beszel            | `metrics` | Own (on the host)           | Create a user with your Pocket ID email, then Add System: `127.0.0.1`, port `45876`         |
| Scrutiny          | `disks`   | Own (on the host)           |                                                                                             |
| Vaultwarden       | `vault`   | Own, Pocket ID              | Open `/admin` with `ADMIN_TOKEN`, invite yourself, register                                 |
| Forgejo           | `git`     | Own, Pocket ID              | `<username>` / `ADMIN_PASSWORD`                                                             |
| Miniflux          | `rss`     | Own, Pocket ID              | `<username>` / `ADMIN_PASSWORD`                                                             |
| Paperless         | `docs`    | Own, Pocket ID              | `<username>` / `ADMIN_PASSWORD`                                                             |
| ntfy              | `ntfy`    | Own                         | `admin` / `ADMIN_PASSWORD`, subscribe to `alerts`, see [Alerts](#alerts) |
| Linkding          | `links`   | Own, Pocket ID              | `<username>` / `ADMIN_PASSWORD`. The extension (in every browser) uses an API token                         |
| Radicale          | `cal`     | Own                         | `<username>` / `ADMIN_PASSWORD`, for CalDAV/CardDAV                                         |
| MeTube            | `dl`      | Tinyauth                    | Paste a link, pick Audio for Navidrome (`/music`), Video for Jellyfin (`/video`)            |
| qBittorrent       | `torrent`  | Tinyauth                    | Categories: `radarr` (`/video/downloads/movies`), `tv-sonarr` (`/video/downloads/series`), `animes` (`/video/downloads/animes`), `general` (`/torrents`). Forward 6881 tcp/udp on the router to seed |
| Navidrome         | `music`    | Tinyauth                    | `admin` / `ADMIN_PASSWORD`, rename it in the app                                            |
| Vikunja           | `tasks`    | Own, Pocket ID              | `<username>` / `ADMIN_PASSWORD` (see `manifests/vikunja.yaml`)                              |
| Immich            | `photos`   | Own, Pocket ID              | The first user you create is admin                                                          |
| Jellyfin          | `media`    | Own                         | Run the wizard. Libraries: `/media/music`, `/media/video/movies`, `/media/video/series`, `/media/video/animes` |
| Jellyfin Vue      | `vue`      | None                        | Alternative frontend; enter `https://media.<domain>` as the server                          |
| Jellystat         | `jellystat` | Tinyauth, own             | Create the admin, then add Jellyfin at `http://jellyfin.jellyfin.svc` with an API key (Dashboard → API Keys) |
| Audiobookshelf    | `books`    | Own                         | First visit creates root. Libraries: `/books`, `/podcasts`                                  |
| Komga             | `comics`   | Own, Pocket ID              | First visit creates admin. Library: `/comics` (`/srv/tank/comics`)                          |
| Home Assistant    | `ha`       | Own                         | First visit runs onboarding (`hostNetwork: true` for LAN discovery)                         |
| IT-Tools          | `tools`    | Tinyauth                    |                                                                                             |
| Dozzle            | `logs`     | Tinyauth                    | Live k3s pod logs across all namespaces                                                     |
| Headlamp          | `kube`      | Tinyauth                    | Acts as its ServiceAccount: reads everything but Secrets, can restart, scale and delete pods (`manifests/headlamp.yaml`) |
| NetAlertX         | `devices`  | Tinyauth                    | Scans `lan.subnet` every few minutes. For new-device alerts: Settings → Publishers → ntfy (`https://ntfy.<domain>`, topic `alerts`, an access token from ntfy) |
| UpSnap            | `wake`     | Tinyauth, own               | First visit creates the admin. Add each machine's MAC; turn on Wake-on-LAN in its BIOS |
| Prowlarr          | `prowlarr` | Tinyauth (`/api/` key)      | Add indexers; sync to `http://sonarr.sonarr.svc` and `http://radarr.radarr.svc`             |
| Sonarr            | `sonarr`   | Tinyauth (`/api/` key)      | Root folders: `/video/series` and `/video/animes`; qBittorrent at `http://qbittorrent.qbittorrent.svc` |
| Radarr            | `radarr`   | Tinyauth (`/api/` key)      | Root folder: `/video/movies`; qBittorrent at `http://qbittorrent.qbittorrent.svc`           |
| Bazarr            | `bazarr`   | Tinyauth (`/api/` key)      | Set Forms auth in UI if exposed externally; connects to Sonarr/Radarr over cluster DNS      |
| Seerr             | `requests` | Own (Jellyfin / OIDC)       | Sign in with Jellyfin; add Jellyfin (`http://jellyfin.jellyfin.svc`), Radarr, and Sonarr    |
| Actual            | `budget`   | Pocket ID                   | Set the server password on first visit                                                      |
| Atuin             | `sh`       | Own                         | Open registration once to `atuin register` (see `manifests/atuin.yaml`). Set `sync_address = "https://sh.<domain>"` |
| wastebin          | `bin`      | None                        | Public: anyone can paste                                                                    |
| Pelican Panel     | `mc`       | Pocket ID     | See [minecraft.md](minecraft.md)                                                            |
| Homebox           | `inventory` | Own                        | First visit creates the account                                                             |
| Speedtest Tracker | `speedtest` | Own                        | First visit creates the admin; tests run on a schedule                                      |
| Umami             | `analytics` | Own                        | Log in as `admin` / `umami` and change it at once. Tracking is public, so no tinyauth     |
| ConvertX          | `convert`   | Tinyauth, own              | Create the account on first visit. Any-to-any conversion, e.g. md to pdf, jpg to webp     |
| Dawarich          | `timeline`  | Own, Pocket ID | `/setup/new` creates the admin. Phones post with the API key from Account (OwnTracks, Overland, the Dawarich app). Takeout files can also go in `/srv/apps/dawarich/watched/<email>/` |
| AirTrail          | `flights`   | Own, Pocket ID | First visit creates the owner, then link Pocket ID in Settings. Import from Flighty, myFlightradar24, App in the Air or a Takeout flight list |
| Wakapi            | `coding`    | Pocket ID                  | Seal its client first ([pocket-id.md](pocket-id.md)). Then the API key from Settings goes in each machine's `~/.config/wakatime/api-key` ([wakapi.md](wakapi.md)) |
| Endurain          | `fitness`   | Own, Pocket ID             | Open it and paste the `setup_token` from `sudo k3s kubectl -n endurain logs deploy/endurain \| grep setup_token` to create the admin. FIT, GPX and TCX uploads, Strava and Garmin sync |
| Koito             | `fm`        | Own                        | `<username>` / `ADMIN_PASSWORD`. Paste its API key into Navidrome (Personal → ListenBrainz). Last.fm, ListenBrainz and Spotify exports go in `/srv/apps/koito/import/` |
| GoatCounter       | `stats`     | Own                        | Make the site and account once: `kubectl -n goatcounter exec -it deploy/goatcounter -- goatcounter db create site -vhost=stats.<domain> -user.email=<you>`. nginx puts its script in every host's HTML pages, paths prefixed with the host; `analytics = false` in `apps.nix` leaves a host out. Apps whose CSP only allows their own scripts don't count. A site outside the repo needs `<script data-goatcounter="https://stats.<domain>/count" async src="//stats.<domain>/count.js"></script>` |
| Recolor           | `recolor`   | Tinyauth                   | Paste hex colors, one per line. `blend` mixes the palette like lutgen, `nearest` snaps to it. Photos, GIFs and SVGs |
| ArchiSteamFarm    | `farm`      | Tinyauth                   | Steam idling and card drops. Needs a bot login first, see Notes |
| Glyph demo        | `glyph-demo` | None                      | Public, made-up data, see Notes                                                             |

## Notes

- Immich and Audiobookshelf can add Pocket ID in their own admin settings.
- SilverBullet and FileBrowser run as you (uid 1000), so their files on tank are yours.
- ArchiSteamFarm needs a bot login once:

  ```sh
  k3s kubectl -n asf create secret generic asf-bot --from-file=farm.json=<file>
  ```

  `farm.json` has `SteamLogin`, `SteamPassword` and `GamesPlayedWhileIdle`. Only `wheel` and the
  `asf` group in Pocket ID get into the web UI; whoever does controls the Steam account. When Steam
  Guard wants a code, the bot stops: type it in the web UI, which starts the bot again.
- The Glyph demo runs glyph's image with its own namespace, password and database, and no backup.
  The database goes with its pod, and Glyph only fills an empty one at its own start. So after
  `glyph-demo-db` was replaced (a Postgres bump, an eviction), the demo is broken, though
  `/healthz` still says ok, until:

  ```sh
  sudo k3s kubectl -n glyph-demo rollout restart deployment/glyph-demo
  ```
- `rateLimit = { rate; burst; }` in `apps.nix` has nginx answer 429 to a client address asking
  faster than that (`proxy.hosts.<name>.rateLimit`). Only the Glyph demo sets it.
- Forgejo push mirrors to GitHub over ssh: use `ssh://git@github.com/<user>/<repo>.git` (without
  `git@`, ssh logs in as `forgejo` and GitHub refuses it). Add the mirror's **Copy public key** to the
  GitHub repo as a deploy key with write access. GitHub's host keys are pinned by the `known-hosts`
  init container in `manifests/forgejo.yaml`; to mirror elsewhere over ssh, add that host's keys
  there too.
- The services call themselves **tapedeck** (`siteName` in `apps.nix`): Forgejo's name, Gatus's
  title and header, SearXNG's instance name, Tinyauth's and Pocket ID's sign-in pages (Pocket ID's
  through `k3s-theme-sync`), and Immich's login message.
- Forgejo's look comes from the repo: a theme per scheme plus the palette NixOS logo
  (`forgejo-themes.nix`), Explore as the landing page, a footer without version or "Powered by",
  and navbar links to Glance and Gatus when they run. `:nixos:` works as an emoji. New repos can
  pick the **Nixtape** label set (`kind/`, `area/`, `host/<each host>`, `status/blocked`,
  `renovate`); an existing repo gets it from Issues → Labels → **Use a preset**. nixtape's issue
  templates (`.forgejo/ISSUE_TEMPLATE/`) add `kind/bug` or `kind/feature` once those labels exist. All of it is in
  `apps.nix` (`forgejoCustom`) and mounted read-only under `custom/`.
- The other apps follow the Stylix palette too, so `rebuild <theme>` recolours them
  (`k3s/themes/`, one template per app filled from `config.themes.palette`):
  - **Own setting, from the repo:** Gatus (`ui.custom-css`, palette logo), Immich (`theme.customCss`),
    Vaultwarden (`user.vaultwarden.scss.hbs`), Mealie (`THEME_*`), Home Assistant (a `nixtape`
    theme: pick it in your profile), Tinyauth's background: one of `wallpapers/`, picked by theme
    name and recoloured to the palette with lutgen.
  - Glance shows the palette logo in its nav, tab and installed-app icon, without its footer;
    Gatus has Home and Git buttons under its header.
  - The same wallpaper sits behind Glance (dimmed) and Navidrome's login; pages nginx already
    adds tags to get a palette `theme-color` (browser bars, installed web apps), and ntfy alerts
    carry the palette logo as their icon.
  - **Jellyfin's `branding.xml`**, written by an init container at every start: the
    **Sign in with Pocket ID** button (`k3s/jellyfin/login-disclaimer.html`) and the palette
    fed to the Catppuccin theme's variables. Dashboard → Branding edits don't survive a restart:
    change those files instead. The splash screen, which is also the login page's backdrop, is
    the recoloured wallpaper; an uploaded one is replaced.
  - **Injected by nginx** (`theme = true` in `apps.nix`): SearXNG (pinned to its dark
    style), linkding, Paperless-ngx, Vikunja and Tinyauth's colours. nginx serves the sheets,
    logo and wallpaper at `/_theme/` on every host.
  - **Through the API** (`k3s-theme-sync`, `theme-sync.sh`): Pocket ID's accent colour, its own
    ID-card logo and favicon (`themes/pocket-id.svg`) and login background, and each Miniflux
    user's stylesheet.
  - nginx's cats error pages get the palette too (`themes/errors.css`). Anubis' challenge page
    can't be styled: its free version has no hook for it. A refused login is a warning in its journal, not a failed unit.
  - Apps with a dark/light switch get the palette in dark mode; keep them on dark (or system).
    Navidrome, Audiobookshelf and the rest keep their own look.
