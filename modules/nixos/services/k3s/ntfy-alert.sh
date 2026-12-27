#!/usr/bin/env bash
# ntfy-alert.sh UNIT PORT TOPIC [ICON]: OnFailure= hook sending UNIT's last log lines to ntfy
set -euo pipefail
unit="$1"
port="$2"
topic="$3"
extra=()
[ -z "${4:-}" ] || extra=(-H "Icon: $4")

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# token via a header file, never argv
token="$(k3s kubectl -n ntfy get secret ntfy -o 'jsonpath={.data.ALERT_TOKEN}' | base64 -d)"
printf 'Authorization: Bearer %s\n' "$token" > "$tmp/headers"

# progress meters (git's \r-joined "Receiving objects" lines) out, lines and the whole
# message capped: ntfy refuses a body over 4096 bytes when attachments are off
journalctl -u "$unit" -n 200 --no-pager -o cat \
  | tr '\r' '\n' \
  | { grep -Ev '^(remote: )?(Enumerating|Counting|Compressing|Receiving|Resolving) objects' || true; } \
  | tail -n 20 \
  | cut -c1-300 \
  | tail -c 3800 \
  | curl -fsS --retry 3 \
    -H @"$tmp/headers" \
    -H "Title: $(hostname): $unit failed" \
    -H "Priority: high" \
    -H "Tags: rotating_light" \
    "${extra[@]}" \
    --data-binary @- \
    "http://127.0.0.1:$port/$topic" >/dev/null
