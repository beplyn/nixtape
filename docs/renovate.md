# Renovate

Every image in `modules/nixos/services/k3s/manifests/` is pinned to a version and its digest
(`postgres:18.7-alpine@sha256:…`), so git says exactly what runs. Renovate runs on hoststop as the
`renovate` app and bumps those pins in the repo. Its commits reach `master` and auto-rebuild deploys
them ([rebuild.md](rebuild.md)). A bad update is undone with `git revert`.

Its rules are in `renovate.json5` at the repo root.

## How an update lands

| Update                          | What Renovate does                                                    |
|---------------------------------|-----------------------------------------------------------------------|
| Patch, minor, digest            | A branch, merged to `master` by Renovate between 02:00 and 05:59 once automerge is on |
| Major                           | A PR in Forgejo, with release notes; you merge it                     |
| Databases' majors (Postgres, PostGIS, MariaDB, Redis, Valkey) | Never: their data needs migrating by hand    |
| Immich's Postgres               | Never: the vector extensions upgrade by hand                          |
| Python's minors                 | A PR: the scripts on it may break                                     |

A release waits 3 days before it's offered; images on ghcr.io have no release dates, so those don't
wait. Immich's server and machine-learning images move together.

Automerge starts **off** (the first rule in `renovate.json5`): everything comes as a PR until you
flip it to `true`.

## Signed commits

auto-rebuild only deploys commits Forgejo verified. So Renovate is its own Forgejo user with its own
GPG key, and it pushes its signed commits to `master` itself (`automergeType: "branch"`).

**Merge Renovate's PRs with "Fast-forward only"** in Forgejo's merge menu. That keeps Renovate's signed
commit on `master`. A merge commit or a squash is signed by nobody, and auto-rebuild refuses it.
Renovate rebases its PRs whenever `master` moves, so fast-forward is always possible.

## The bot account: `k3s-renovate-sync`

At boot and whenever it changes, `k3s-renovate-sync` (`renovate-sync.sh`) makes sure that:

- the `renovate` user exists in Forgejo
- it has a working API token and a GPG key, both kept in the `renovate` Secret in the `renovate` namespace.
  The token's scopes are `scopes` in `renovate-sync.sh`; changing them makes a new token on the next switch
- the key is on its account and Forgejo verifies its email (`renovate@noreply.<forgejo host>`)
- it can push to the repo from `vars.toml`; the admin login (`ADMIN_PASSWORD`) adds it the first time

Existing ones are kept. A dead token or a lost key is replaced. If the admin password was changed,
adding the collaborator fails with a message: add `renovate` with Write under the repo's
Settings → Collaborators, then `sudo systemctl restart k3s-renovate-sync`.

If `master` is a protected branch, allow `renovate` to push to it.

## Cheat sheet

| I want to…                          | Run / do                                                                  |
|-------------------------------------|---------------------------------------------------------------------------|
| See what's pending                  | The "Dependency Dashboard" issue in the repo                              |
| Run it now                          | `sudo k3s kubectl -n renovate create job --from=cronjob/renovate renovate-now` |
| Read its last run                   | `sudo k3s kubectl -n renovate logs job/<name>` (`get jobs` lists them)    |
| Undo an update                      | `git revert <commit>` and push                                            |
| Release notes from GitHub in PRs    | Add a GitHub token (no scopes): `sudo k3s kubectl -n renovate patch secret renovate -p '{"stringData":{"GITHUB_TOKEN":"<token>"}}'` |
| Re-run the account setup            | `sudo systemctl restart k3s-renovate-sync`                                |

It runs every hour at :17. A run that fails shows on the dashboard issue and in the job's logs; it
doesn't alert on ntfy.

Pull before you push from a checkout: Renovate's commits land on `master` too.
