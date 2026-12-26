#!/usr/bin/env bash
# renovate-sync.sh PORT OWNER/REPO EMAIL: the renovate Forgejo user, its token and GPG key
# in the renovate Secret, the key on its account (so Forgejo verifies its commits) and write
# access to the repo. Existing ones are kept; a dead token, one with other scopes than
# $scopes, or a lost key is replaced.
set -euo pipefail
shopt -s inherit_errexit
api="http://127.0.0.1:$1/api/v1"
repo="$2"
email="$3"
bot=renovate
# what Renovate needs on Forgejo: the repo and its PRs, issues for the dashboard, owner lookups
scopes="write:repository,write:issue,write:user,read:organization,read:package"

kubectl() { k3s kubectl "$@"; }
forgejo() { kubectl -n forgejo exec deploy/forgejo -c forgejo -- gitea "$@"; }

for _ in $(seq 60); do
  kubectl get --raw /readyz >/dev/null 2>&1 && break
  sleep 5
done
kubectl get --raw /readyz >/dev/null
kubectl -n forgejo rollout status deploy/forgejo --timeout=10m >/dev/null

# tokens and keys via files, never argv (ps)
tmp="$(mktemp -d)"
export GNUPGHOME="$tmp/gnupg"
mkdir -m 0700 "$GNUPGHOME"
trap 'gpgconf --kill gpg-agent 2>/dev/null; rm -rf "$tmp"' EXIT

kubectl get namespace renovate >/dev/null 2>&1 || kubectl create namespace renovate >/dev/null
kubectl -n renovate get secret renovate >/dev/null 2>&1 \
  || kubectl -n renovate create secret generic renovate >/dev/null

# key KEY: the Secret's value, empty when missing
key() {
  kubectl -n renovate get secret renovate -o jsonpath="{.data.$1}" | base64 -d
}

# store KEY FILE: one key into the Secret, the others kept
store() {
  jq -n --rawfile v "$2" --arg k "$1" '{data: {($k): ($v | @base64)}}' > "$tmp/patch.json"
  kubectl -n renovate patch secret renovate --type merge --patch-file "$tmp/patch.json" >/dev/null
}

# bot_api METHOD PATH [-]: as the bot; the HTTP code, the body in $tmp/body; "-" sends stdin
bot_api() {
  local body=()
  [ "${3:-}" != - ] || body=(-H 'Content-Type: application/json' --data-binary @-)
  curl -sS -o "$tmp/body" -w '%{http_code}' -X "$1" -H @"$tmp/hdr" "${body[@]}" "$api$2"
}

if ! forgejo admin user list | awk -v u="$bot" '$2 == u { found = 1 } END { exit !found }'; then
  forgejo admin user create --username "$bot" --email "$email" --random-password \
    --must-change-password=false >/dev/null
  echo "user $bot: created"
fi

key TOKEN > "$tmp/TOKEN"
printf 'Authorization: token %s\n' "$(cat "$tmp/TOKEN")" > "$tmp/hdr"
if [ ! -s "$tmp/TOKEN" ] || [ "$(key SCOPES)" != "$scopes" ] || [ "$(bot_api GET /user)" != 200 ]; then
  forgejo admin user generate-access-token --username "$bot" --token-name "renovate-$(date +%s)" \
    --scopes "$scopes" --raw | tr -d '\r\n' > "$tmp/TOKEN"
  store TOKEN "$tmp/TOKEN"
  printf '%s' "$scopes" > "$tmp/SCOPES"
  store SCOPES "$tmp/SCOPES"
  printf 'Authorization: token %s\n' "$(cat "$tmp/TOKEN")" > "$tmp/hdr"
  echo "token: new"
fi
code="$(bot_api GET /user)"
[ "$code" = 200 ] || { echo "the new token gets $code from Forgejo" >&2; exit 1; }

key GPG_KEY > "$tmp/GPG_KEY"
if [ ! -s "$tmp/GPG_KEY" ] || ! gpg --batch --import "$tmp/GPG_KEY" 2>/dev/null; then
  gpg --batch --pinentry-mode loopback --passphrase '' \
    --quick-gen-key "Renovate <$email>" ed25519 sign never 2>/dev/null
  gpg --batch --armor --export-secret-keys "$email" > "$tmp/GPG_KEY"
  store GPG_KEY "$tmp/GPG_KEY"
  echo "gpg key: new"
fi
fpr="$(gpg --batch --with-colons --list-secret-keys "$email" | awk -F: '$1 == "fpr" { print $10; exit }')"

# the public key on the bot's account, its email verified there
# jq: the listed key whose id ends our fingerprint
# shellcheck disable=SC2016
mine='[.[] | select(.key_id as $k | $f | ascii_upcase | endswith($k | ascii_upcase))][0] // empty'
[ "$(bot_api GET /user/gpg_keys)" = 200 ] || { echo "can't list $bot's GPG keys" >&2; exit 1; }
if [ -z "$(jq -c --arg f "$fpr" "$mine" "$tmp/body")" ]; then
  gpg --batch --armor --export "$email" | jq -Rs '{armored_public_key: .}' > "$tmp/pub.json"
  code="$(bot_api POST /user/gpg_keys - < "$tmp/pub.json")"
  [ "$code" = 201 ] || { echo "adding the GPG key got $code: $(cat "$tmp/body")" >&2; exit 1; }
  echo "gpg key: on $bot's account"
  bot_api GET /user/gpg_keys >/dev/null
fi
if ! jq -e --arg f "$fpr" "$mine | any(.emails[]?; .verified)" "$tmp/body" >/dev/null; then
  echo "Forgejo doesn't verify $email on the key: auto-rebuild would refuse renovate's commits" >&2
  exit 1
fi

# write access: the admin adds it, once
[ "$(bot_api GET "/repos/$repo")" = 200 ] || { echo "$bot can't see $repo" >&2; exit 1; }
if ! jq -e '.permissions.push' "$tmp/body" >/dev/null; then
  owner="${repo%%/*}"
  password="$(kubectl -n forgejo get secret forgejo -o jsonpath='{.data.ADMIN_PASSWORD}' | base64 -d)"
  printf 'machine 127.0.0.1 login %s password %s\n' "$owner" "$password" > "$tmp/netrc"
  unset password
  code="$(echo '{"permission":"write"}' | curl -sS -o "$tmp/body" -w '%{http_code}' --netrc-file "$tmp/netrc" \
    -X PUT -H 'Content-Type: application/json' --data-binary @- "$api/repos/$repo/collaborators/$bot")"
  if [ "$code" != 204 ]; then
    echo "adding $bot to $repo got $code (ADMIN_PASSWORD changed?)." >&2
    echo "Add it by hand: $repo → Settings → Collaborators → $bot, Write." >&2
    exit 1
  fi
  echo "$repo: $bot can push"
fi
