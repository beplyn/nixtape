# shellcheck shell=bash
# anubis-key: make the signing key once, so pass cookies outlive restarts. 32 random
# bytes as hex: the ed25519 seed ED25519_PRIVATE_KEY_HEX_FILE wants.
set -euo pipefail
: "${STATE_DIRECTORY:?set by systemd}"
key="$STATE_DIRECTORY/key"
[ -s "$key" ] && exit 0
umask 077
od -An -tx1 -N32 /dev/urandom | tr -d ' \n' > "$key.tmp"
mv -f "$key.tmp" "$key"
