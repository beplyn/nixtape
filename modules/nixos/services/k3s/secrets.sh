#!/usr/bin/env bash
# secrets.sh SPEC: add missing keys per line; never rotate existing ones.
# KEY = random hex, KEY=ntfy-token, KEY=bcrypt:OTHER (hash of another key), KEY=laravel, KEY=fernet,
# KEY=from:APP (the same key of another app)
set -euo pipefail

kubectl() { k3s kubectl "$@"; }

# the API server takes a while after k3s starts
for _ in $(seq 60); do
  kubectl get --raw /readyz >/dev/null 2>&1 && break
  sleep 5
done
kubectl get --raw /readyz >/dev/null

# values via files, never argv (ps)
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

generate() {
  case "$1" in
    "")
      openssl rand -hex 32 | tr -d '\n'
      ;;
    # tk_ plus 29 chars, as ntfy accepts
    ntfy-token)
      local s
      s="$(head -c 1000 /dev/urandom | tr -dc 'a-z0-9')"
      printf 'tk_%s' "${s:0:29}"
      ;;
    # ntfy wants cost ≥10
    bcrypt:*)
      mkpasswd -m bcrypt -R 10 -s < "$tmp/${1#bcrypt:}" | tr -d '\n'
      ;;
    # base64 of 32 random bytes
    laravel)
      printf 'base64:%s' "$(openssl rand -base64 32 | tr -d '\n')"
      ;;
    # url-safe base64 of 32 random bytes
    fernet)
      openssl rand -base64 32 | tr '+/' '-_' | tr -d '\n'
      ;;
    # $2: the key; empty fails here, and the next start tries again
    from:*)
      kubectl -n "${1#from:}" get secret "${1#from:}" -o "jsonpath={.data.$2}" | base64 -d > "$tmp/from"
      [ -s "$tmp/from" ] || { echo "no $2 in ${1#from:}" >&2; exit 1; }
      cat "$tmp/from"
      ;;
    *)
      echo "unknown secret kind: $1" >&2
      exit 1
      ;;
  esac
}

while read -r ns name specs; do
  [ -n "$ns" ] || continue
  rm -f "$tmp"/*
  # the app's manifest may not be applied yet
  kubectl get namespace "$ns" >/dev/null 2>&1 || kubectl create namespace "$ns"

  exists=0
  have=" "
  if kubectl -n "$ns" get secret "$name" >/dev/null 2>&1; then
    exists=1
    # shellcheck disable=SC2016 # a go template, not shell
    have=" $(kubectl -n "$ns" get secret "$name" -o go-template='{{range $k, $v := .data}}{{$k}} {{end}}')"
  fi

  data=""
  for spec in $specs; do
    key="${spec%%=*}"
    kind=""
    [ "$spec" = "$key" ] || kind="${spec#*=}"
    if [[ "$have" == *" $key "* ]]; then
      # a later bcrypt: may hash it
      kubectl -n "$ns" get secret "$name" -o "jsonpath={.data.$key}" | base64 -d > "$tmp/$key"
      continue
    fi
    generate "$kind" "$key" > "$tmp/$key"
    data+="${data:+,}\"$key\":\"$(base64 -w0 < "$tmp/$key")\""
  done
  [ -n "$data" ] || continue

  [ "$exists" = 1 ] || kubectl -n "$ns" create secret generic "$name"
  printf '{"data":{%s}}' "$data" > "$tmp/patch.json"
  kubectl -n "$ns" patch secret "$name" --type merge --patch-file "$tmp/patch.json"
done < "$1"
