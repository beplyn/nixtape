#!/usr/bin/env bash
# theme-sync.sh SPEC: palette settings the apps keep in their database (apps.nix' themeSpec):
# Pocket ID's accent colour, logo, favicon and background, and every Miniflux user's
# stylesheet. Theming is cosmetic, so an app that doesn't answer is skipped with a warning,
# not a failed unit.
set -euo pipefail
shopt -s inherit_errexit
spec="$1"

kubectl() { k3s kubectl "$@"; }
warn() { printf 'theme-sync: %s\n' "$*" >&2; }

for _ in $(seq 60); do
  kubectl get --raw /readyz >/dev/null 2>&1 && break
  sleep 5
done
kubectl get --raw /readyz >/dev/null

# keys via files, never argv (ps)
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# secret NS NAME KEY: a Secret's value, empty if missing
secret() {
  kubectl -n "$1" get secret "$2" -o jsonpath="{.data.$3}" 2>/dev/null | base64 -d || true
}

# up URL: waits up to 5 minutes for any HTTP answer (the pod may be restarting)
up() {
  local _
  for _ in $(seq 60); do
    [ "$(curl -s -o /dev/null -w '%{http_code}' "$1" || true)" != 000 ] && return 0
    sleep 5
  done
  return 1
}

# image NAME FILE [QUERY]: uploads one of Pocket ID's application images
pid_image() {
  if curl -fsS -o /dev/null -X PUT -H @"$tmp/pid-hdr" -F "file=@$2" \
    "$base/application-images/$1${3:-}"; then
    echo "Pocket ID $1${3:-}: $(basename "$2")"
  else
    warn "Pocket ID didn't take the $1 image"
  fi
}

pocket_id() {
  local accent="$2" logo="$3" background="$4" name="$5" key current
  # global: pid_image uses it
  base="http://127.0.0.1:$1/api"
  up "$base/healthz" || { warn "Pocket ID didn't answer; accent colour left as is"; return 0; }
  key="$(secret pocket-id pocket-id STATIC_API_KEY)"
  [ -n "$key" ] || { warn "no STATIC_API_KEY in the pocket-id Secret yet"; return 0; }
  printf 'X-API-Key: %s\n' "$key" > "$tmp/pid-hdr"
  unset key
  if ! curl -fsS -H @"$tmp/pid-hdr" "$base/application-configuration/all" > "$tmp/pid.json"; then
    warn "Pocket ID refused STATIC_API_KEY"
    return 0
  fi
  # palette logo (light and dark pages alike), favicon and wallpaper; the unit only
  # reruns on a new spec, so on a theme switch
  pid_image logo "$logo" '?light=true'
  pid_image logo "$logo" '?light=false'
  pid_image favicon "$logo"
  pid_image background "$background"
  current="$(jq -r 'map({(.key): .value}) | add | "\(.accentColor) \(.appName)"' "$tmp/pid.json")"
  [ "$current" != "$accent $name" ] || return 0
  # the update takes the whole configuration: send back what's there, accent and name changed
  if jq --arg c "$accent" --arg n "$name" 'map({(.key): .value}) | add | .accentColor = $c | .appName = $n' "$tmp/pid.json" \
    | curl -fsS -o /dev/null -X PUT -H @"$tmp/pid-hdr" -H 'Content-Type: application/json' \
      --data-binary @- "$base/application-configuration"; then
    echo "Pocket ID accent colour and name: $accent, $name"
  else
    warn "Pocket ID didn't take the accent colour and name"
  fi
}

miniflux() {
  local base="http://127.0.0.1:$1/v1" sheet="$2" user password id
  up "$base/healthcheck" || { warn "Miniflux didn't answer; stylesheets left as is"; return 0; }
  user="$(kubectl -n miniflux get deploy miniflux \
    -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="ADMIN_USERNAME")].value}')"
  password="$(secret miniflux miniflux ADMIN_PASSWORD)"
  printf 'machine 127.0.0.1 login %s password %s\n' "$user" "$password" > "$tmp/netrc"
  unset password
  if ! curl -fsS --netrc-file "$tmp/netrc" "$base/users" > "$tmp/users.json"; then
    warn "Miniflux refused $user's ADMIN_PASSWORD (changed in the app?); stylesheets left as is"
    return 0
  fi
  jq -n --rawfile s "$sheet" '{stylesheet: $s}' > "$tmp/sheet.json"
  # users whose stylesheet differs
  for id in $(jq -r --rawfile s "$sheet" '.[] | select(.stylesheet != $s) | .id' "$tmp/users.json"); do
    if curl -fsS -o /dev/null --netrc-file "$tmp/netrc" -X PUT -H 'Content-Type: application/json' \
      --data-binary @"$tmp/sheet.json" "$base/users/$id"; then
      echo "Miniflux user $id: palette stylesheet"
    else
      warn "Miniflux didn't take the stylesheet for user $id"
    fi
  done
}

if jq -e '.pocketId' "$spec" >/dev/null; then
  pocket_id "$(jq -r .pocketId.port "$spec")" "$(jq -r .pocketId.accent "$spec")" \
    "$(jq -r .pocketId.logo "$spec")" "$(jq -r .pocketId.background "$spec")" \
    "$(jq -r .pocketId.name "$spec")"
fi
if jq -e '.miniflux' "$spec" >/dev/null; then
  miniflux "$(jq -r .miniflux.port "$spec")" "$(jq -r .miniflux.stylesheet "$spec")"
fi
