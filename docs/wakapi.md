# Wakapi

Self-hosted WakaTime at `https://coding.<domain>`. Every client sends through `wakatime-cli` (or the
browser add-on) to it; the stats, per language, project and editor, are on its dashboard.

| Client      | What sends                                                    | Set up in                                  |
|-------------|---------------------------------------------------------------|--------------------------------------------|
| Neovim      | vim-wakatime, from the first buffer                           | `rocks.toml`                               |
| fish        | each command, its program as the entity, its git repo the project | `dotfiles/fish/.config/fish/conf.d/wakatime.fish` |
| Zen, LibreWolf | the WakaTime add-on, sites you browse                      | `packages/browsers.nix` (force-installed)  |
| All of them | `~/.wakatime.cfg`: `api_url`, and the key read from a file     | `dotfiles/wakatime/.wakatime.cfg.tmpl`     |

## First time

1. Seal Wakapi's Pocket ID client ([pocket-id.md](pocket-id.md)); Wakapi doesn't start without it.
2. Log in at `https://coding.<domain>`, copy the API key from Settings.
3. On each machine, put it where `~/.wakatime.cfg` reads it, then restart fish and Neovim:

   ```sh
   mkdir -p ~/.config/wakatime
   install -m 0600 /dev/stdin ~/.config/wakatime/api-key   # paste, then Ctrl-D
   ```

4. In the browser, open the WakaTime add-on's options: API URL `https://coding.<domain>/api`, the same as `wakatime-cli`,
   and the same key. The add-on keeps its own settings, so this is once per browser profile.

The fish hook stays off until the key file has something in it. Neovim asks for a key when the
file is missing **or empty**, and an answer there goes into the rendered `~/.wakatime.cfg`
(gitignored), which the next `theme` or `rebuild` overwrites, so it asks again. Put the key in
the file instead; `wakatime-cli --today` tells you it works.

## README badge

Turn on public stats in Settings → Permissions, then:

```md
![coding time](https://img.shields.io/endpoint?url=https://coding.<domain>/api/compat/shields/v1/<user>/interval:any&label=coding&color=cba6f7)
```
