# Pocket ID logins

Lets an app offer "log in with Pocket ID" next to its own login. Nothing here is done by hand:
**`k3s-oidc-sync`** runs on every boot and every switch that changes an app's `oidc`. It logs in
with Pocket ID's `STATIC_API_KEY` (made by `secrets.sh`) and:

| Step | What it does |
|---|---|
| Clients | Makes each app's client (ID = the app's name) or adopts the one you made by hand, matched by the old Secret or a callback URL, and keeps its callback URLs as `apps.nix` has them |
| Secrets | Writes `<app>-oidc` (`CLIENT_ID`, `CLIENT_SECRET`) in the app's namespace and restarts its pods. A working secret is never rotated; a lost one gets a new one, and old ones stay valid |
| Groups | Makes `wheel` and a group per tinyauth app (its ACL), and puts your own account in `wheel` |

Log: `journalctl -u k3s-oidc-sync`. Run it again: `sudo systemctl restart k3s-oidc-sync`.

## Add one

```nix
myapp = {
  host = "my";
  oidc.callbacks = [ "/oauth/callback" ];   # paths on https://my.<domain>; full URIs (app://...) as they are
  # oidc.public = true;                      # no secret (PKCE), like oCIS's web client
  # oidc.groups = [ "family" ];              # only these groups may log in
};
```

Then point the manifest at the Secret `myapp-oidc` (`optional: true` if the app should start without it).
Who's in a group stays yours to set in Pocket ID.

## Then, per app

| App         | First login |
|-------------|-------------|
| tinyauth    | Nobody gets past Tinyauth until its client exists, so Pocket ID must be set up first |
| forgejo     | Browser logins are Pocket ID only |
| miniflux    | Settings → "Link my Pocket ID account" |
| paperless   | My Profile → connect Pocket ID. Give your account your Pocket ID email first, or it makes a second one |
| vikunja     | Give your account your Pocket ID email first, or it makes a second one |
| mealie      | Give your account your Pocket ID email first |
| vaultwarden | "Use single sign-on" on the login page |
| immich      | Login button on the web and in the app |
| linkding    | Login button; use the same email as your local account |
| actual      | Pocket ID is the only login (`ACTUAL_LOGIN_METHOD=openid`) |
| komga       | Auto-creates the account on first login |
| dawarich    | Auto-creates accounts; give your admin your Pocket ID email first |
| airtrail    | Auto-creates accounts; create the owner first, then link it in Settings |
| wakapi      | Pocket ID is the only login |

## Set in the app's own UI

These keep OIDC in their database, so copy the ID and secret in once:

```sh
kubectl -n <app> get secret <app>-oidc -o go-template='{{range $k, $v := .data}}{{$k}}: {{$v | base64decode}}{{"\n"}}{{end}}'
```

- **Endurain:** Settings → Identity providers → Pocket ID preset (issuer `https://id.<domain>`,
  scopes `openid profile email`), and turn on "Allow new user sign-ups through single sign-on".
- **Audiobookshelf:** Settings → Authentication → OpenID Connect, issuer `https://id.<domain>`.
- **Pelican (minecraft):** its client has no callbacks in `apps.nix`; set them in Pocket ID.
- **No Pocket ID:** Jellyfin, ntfy, Radicale, Navidrome, Atuin, Koito. Navidrome and FileBrowser log in
  through Tinyauth's `Remote-User` header instead.
