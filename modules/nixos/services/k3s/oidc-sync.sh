#!/usr/bin/env bash
# oidc-sync.sh SPEC PORT: syncs Pocket ID's clients and groups to SPEC (apps.nix' oidc) and
# writes each <app>-oidc Secret. Working secrets are never rotated; lost ones are replaced.
set -euo pipefail
shopt -s inherit_errexit
spec="$1"
base="http://127.0.0.1:$2/api"

kubectl() { k3s kubectl "$@"; }

for _ in $(seq 60); do
  kubectl get --raw /readyz >/dev/null 2>&1 && break
  sleep 5
done
kubectl get --raw /readyz >/dev/null

# keys and secrets via files, never argv (ps)
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# the seal-oidc Secrets this replaces: without their SealedSecret owner pruning skips
# them, so apps keep their client
for app in $(jq -r '.apps[].app' "$spec"); do
  if kubectl -n "$app" get secret "$app-oidc" -o jsonpath='{.metadata.ownerReferences[*].kind}' 2>/dev/null \
    | grep -qw SealedSecret; then
    kubectl -n "$app" patch secret "$app-oidc" --type json \
      -p '[{"op":"remove","path":"/metadata/ownerReferences"}]'
  fi
done

# STATIC_API_KEY: a userless admin from k3s-app-secrets
for _ in $(seq 60); do
  key="$(kubectl -n pocket-id get secret pocket-id -o jsonpath='{.data.STATIC_API_KEY}' 2>/dev/null | base64 -d)" || true
  if [ -n "$key" ]; then
    printf 'X-API-Key: %s\n' "$key" > "$tmp/hdr"
    curl -fsS -g -o /dev/null -H @"$tmp/hdr" "$base/oidc/clients?pagination[limit]=1" 2>/dev/null && break
  fi
  sleep 5
done
unset key
if [ ! -s "$tmp/hdr" ] || ! curl -fsS -g -o /dev/null -H @"$tmp/hdr" "$base/oidc/clients?pagination[limit]=1"; then
  echo "Pocket ID's API didn't answer with STATIC_API_KEY" >&2
  exit 1
fi

# api METHOD PATH [-]: response on stdout; "-" sends stdin as JSON
api() {
  local body=()
  [ "${3:-}" != - ] || body=(-H 'Content-Type: application/json' --data-binary @-)
  curl -sS -g --fail-with-body -X "$1" -H @"$tmp/hdr" "${body[@]}" "$base$2"
}

# all of PATH's pages as one array
list() {
  local page=1 pages
  while :; do
    api GET "$1?pagination[limit]=100&pagination[page]=$page" > "$tmp/page.json"
    jq -c '.data[]' "$tmp/page.json"
    pages="$(jq '.pagination.totalPages' "$tmp/page.json")"
    [ "$page" -lt "$pages" ] || break
    page=$((page + 1))
  done | jq -s .
}

# group NAME: its id, created if missing
group() {
  local id
  id="$(jq -r --arg n "$1" '.[] | select(.name == $n) | .id' "$tmp/groups.json")"
  if [ -z "$id" ]; then
    id="$(jq -n --arg n "$1" '{name: $n, friendlyName: $n}' | api POST /user-groups - | jq -r .id)"
    list /user-groups > "$tmp/groups.json"
    echo "group $1: created" >&2
  fi
  printf '%s' "$id"
}

list /user-groups > "$tmp/groups.json"
for g in $(jq -r '.groups[]' "$spec"); do
  group "$g" >/dev/null
done

# the admin's account in wheel, for tinyauth
admin="$(jq -r .admin "$spec")"
uid="$(api GET "/users?search=$admin" | jq -r --arg u "$admin" '.data[] | select(.username == $u) | .id')"
if [ -n "$uid" ]; then
  wheel="$(group wheel)"
  api GET "/user-groups/$wheel" > "$tmp/wheel.json"
  if ! jq -e --arg u "$uid" 'any(.users[]; .id == $u)' "$tmp/wheel.json" >/dev/null; then
    jq --arg u "$uid" '{userIds: ([.users[].id] + [$u])}' "$tmp/wheel.json" | api PUT "/user-groups/$wheel/users" - >/dev/null
    echo "group wheel: added $admin" >&2
  fi
else
  echo "no Pocket ID user $admin yet: wheel left as is" >&2
fi

failed=()
list /oidc/clients > "$tmp/clients.json"
while read -r want; do
  app="$(jq -r .app <<< "$want")"
  # one failure doesn't stop the rest ("if !" would disable set -e inside)
  set +e
  (
    set -e
    rm -f "$tmp/CLIENT_ID" "$tmp/CLIENT_SECRET"
    kubectl get namespace "$app" >/dev/null 2>&1 || kubectl create namespace "$app" >/dev/null
    have="$(kubectl -n "$app" get secret "$app-oidc" -o jsonpath='{.data.CLIENT_ID}' 2>/dev/null | base64 -d)" || true

    if [ -n "$have" ] && jq -e --arg id "$have" 'any(.[]; .id == $id)' "$tmp/clients.json" >/dev/null; then
      id="$have"
    else
      # made by hand earlier: matched by id or callback
      id="$(jq -r --argjson w "$want" '
        [.[] | select(.id == $w.app or any(.callbackURLs[]?; IN($w.callbacks[])))][0].id // empty
      ' "$tmp/clients.json")"
      if [ -z "$id" ]; then
        jq -n --argjson w "$want" '{id: $w.app, name: $w.name, callbackURLs: $w.callbacks,
          logoutCallbackURLs: [], isPublic: $w.public, pkceEnabled: $w.public}' \
          | api POST /oidc/clients - > "$tmp/created.json"
        id="$(jq -r .id "$tmp/created.json")"
        jq -j '.createdSecret.secret // empty' "$tmp/created.json" > "$tmp/CLIENT_SECRET"
        rm "$tmp/created.json"
        echo "$app: client created" >&2
      else
        echo "$app: adopted client $id" >&2
      fi
      printf '%s' "$id" > "$tmp/CLIENT_ID"
    fi

    # callbacks and group restriction as in apps.nix (no callbacks: left to the UI)
    api GET "/oidc/clients/$id" > "$tmp/client.json"
    jq --argjson w "$want" '
      (if $w.callbacks != [] then .callbackURLs = $w.callbacks else . end)
      | (if $w.groups != null then .isGroupRestricted = ($w.groups != []) else . end)
    ' "$tmp/client.json" > "$tmp/new.json"
    if ! jq -e --slurpfile n "$tmp/new.json" \
      '(.callbackURLs | sort) == ($n[0].callbackURLs | sort) and .isGroupRestricted == $n[0].isGroupRestricted' \
      "$tmp/client.json" >/dev/null; then
      api PUT "/oidc/clients/$id" - < "$tmp/new.json" >/dev/null
      echo "$app: callbacks/groups updated" >&2
    fi
    if [ "$(jq -c '.groups // [] | length' <<< "$want")" != 0 ]; then
      ids="$(for g in $(jq -r '.groups[]' <<< "$want"); do group "$g"; echo; done | jq -R . | jq -sc .)"
      if [ "$(jq -c '[.allowedUserGroups[].id] | sort' "$tmp/client.json")" != "$(jq -c sort <<< "$ids")" ]; then
        jq -n --argjson g "$ids" '{userGroupIds: $g}' | api PUT "/oidc/clients/$id/allowed-user-groups" - >/dev/null
        echo "$app: allowed groups set" >&2
      fi
    fi

    # new or adopted client, or a Secret without its key: issue one
    if [ ! -e "$tmp/CLIENT_ID" ] && ! jq -e .public <<< "$want" >/dev/null \
      && [ -z "$(kubectl -n "$app" get secret "$app-oidc" -o jsonpath='{.data.CLIENT_SECRET}')" ]; then
      printf '%s' "$id" > "$tmp/CLIENT_ID"
    fi
    [ -e "$tmp/CLIENT_ID" ] || exit 0
    files=(--from-file="$tmp/CLIENT_ID")
    if ! jq -e .public <<< "$want" >/dev/null; then
      # old secrets stay valid, so hand-configured apps keep working
      if [ ! -s "$tmp/CLIENT_SECRET" ]; then
        openssl rand -hex 32 | tr -d '\n' > "$tmp/CLIENT_SECRET"
        jq -Rn '{secret: input}' < "$tmp/CLIENT_SECRET" | api POST "/oidc/clients/$id/secrets" - >/dev/null
      fi
      files+=(--from-file="$tmp/CLIENT_SECRET")
    fi
    kubectl -n "$app" delete secret "$app-oidc" --ignore-not-found >/dev/null
    kubectl -n "$app" create secret generic "$app-oidc" "${files[@]}" >/dev/null
    # read by env and init containers at start
    kubectl -n "$app" rollout restart deployment >/dev/null 2>&1 || true
    echo "$app: $app-oidc written, pods restarted" >&2
  )
  rc=$?
  set -e
  [ "$rc" = 0 ] || failed+=("$app")
done < <(jq -c '.apps[]' "$spec")

if [ "${#failed[@]}" -gt 0 ]; then
  echo "failed: ${failed[*]}" >&2
  exit 1
fi
