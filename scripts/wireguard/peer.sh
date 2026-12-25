#!/usr/bin/env bash
# Store a host's wg0 public key in vars/vars.toml: peer.sh <host> <pubkey>
set -euo pipefail

# hosts are hosts/'s directories, so new hosts need no edit
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
hosts="$(find "$repo/hosts" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort | paste -sd'|' -)"

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <$hosts> <pubkey>" >&2
  exit 2
fi
host=$1
key=$2

if [[ ! "|$hosts|" == *"|$host|"* ]]; then
  echo "unknown host: $host (expected one of: $hosts)" >&2
  exit 2
fi
# 32 bytes base64: 43 characters and '='
if [[ ! "$key" =~ ^[A-Za-z0-9+/]{43}=$ ]]; then
  echo "not a wireguard public key" >&2
  exit 2
fi

file="$repo/vars/vars.toml"
# in place, keeping comments
if grep -q "^${host} = " "$file"; then
  sed -i "s|^${host} = .*|${host} = \"${key}\"|" "$file"
else
  printf '%s = "%s"\n' "$host" "$key" >> "$file"
fi
echo "stored $host in $file; commit it"
