# shellcheck shell=bash
# keys: this machine's GPG signing and SSH keys. Makes missing ones, replaces expired or
# revoked GPG keys, offers to drop other machines' old secret keys. rebuild runs it when
# needed; run it any time.

ask=$'\e[35m'""$'\e[0m'

# expired or revoked keys are replaced, not renewed
for fpr in $(gpg --with-colons --list-secret-keys "=$uid" 2>/dev/null \
    | awk -F: '$1 == "sec" { dead = ($2 == "e" || $2 == "r") } $1 == "fpr" && dead { print $10; dead = 0 }' || true); do
  warn "GPG key $fpr for $uid expired or revoked, replacing it."
  gpg --batch --yes --delete-secret-and-public-key "$fpr"
done

# "No secret key" means none; other failures (a lock) must not make a second
key_check="$(gpg --with-colons --list-secret-keys "=$uid" 2>&1 || true)"
if grep -q '^sec:' <<< "$key_check"; then
  have_key=true
elif grep -q 'No secret key' <<< "$key_check"; then
  have_key=false
else
  err "gpg could not read its keyring: $key_check"
  err "If it waits on a lock, run: gpgconf --kill all   (then run rebuild again)"
  exit 1
fi

if ! $have_key; then
  info "No GPG signing key for $uid, generating one."
  while true; do
    read_hidden pass "$key GPG passphrase (empty for an unprotected key): "
    if [ -z "$pass" ]; then
      read -rp "$ask Key will be stored unencrypted. Continue? [y/N] " insecure
      [[ "$insecure" == [yY]* ]] && break
    else
      read_hidden pass2 "$key Repeat passphrase: "
      # shellcheck disable=SC2154 # set by read_hidden
      [ "$pass" = "$pass2" ] && break
      err "passphrases do not match"
    fi
  done
  # via stdin, out of argv; empty leaves the key unprotected
  printf '%s' "$pass" | gpg --batch --pinentry-mode loopback --passphrase-fd 0 \
    --quick-generate-key "$uid" ed25519 sign 6m
  unset pass pass2
  upload "Upload the output of \`gpg --armor --export '=$uid'\` to @forgejoHost@."
fi

# one signing key per machine, this host's newest. Others of ours are offered for
# removal; only the secret half goes, so old signatures still verify.
mine="$(gpg --with-colons --list-secret-keys "=$uid" 2>/dev/null \
  | awk -F: '$1 == "sec" { c = $6 } $1 == "fpr" && c { print c, $10; c = "" }' | sort -n | tail -n1 | cut -d' ' -f2)"
stale=()
while IFS=: read -r fpr name; do
  [ -n "$fpr" ] && [ "$fpr" != "$mine" ] && stale+=("$fpr:$name")
done < <(gpg --with-colons --list-secret-keys "@email@" 2>/dev/null | awk -F: '
  $1 == "sec" { want = 1; fpr = "" }
  $1 == "fpr" && want && fpr == "" { fpr = $10 }
  $1 == "uid" && want && fpr != "" { if ($10 ~ /^@username@ \(.*\) </) print fpr ":" $10; want = 0 }')
if [ "${#stale[@]}" -gt 0 ]; then
  warn "This machine signs with $uid, but has other secret signing keys too:"
  for s in "${stale[@]}"; do printf '    %s  %s\n' "${s%%:*}" "${s#*:}" >&2; done
  read -rp "$ask Remove their secret keys (public keys stay)? [y/N] " drop
  if [[ "$drop" == [yY]* ]]; then
    for s in "${stale[@]}"; do gpg --batch --yes --delete-secret-keys "${s%%:*}"; done
    info "Removed ${#stale[@]} old secret key(s)."
  fi
fi

if [ ! -e "$sshKey" ]; then
  info "No SSH key at $sshKey, generating one."
  mkdir -p "$(dirname "$sshKey")"
  ssh-keygen -q -t ed25519 -f "$sshKey" -N "" -C "@username@@@hostName@"
  upload "Upload $sshKey.pub to @forgejoHost@."
elif [ "$(cut -d' ' -f3- "$sshKey.pub")" != "@username@@@hostName@" ]; then
  # older key: only its comment changes
  ssh-keygen -q -c -f "$sshKey" -C "@username@@@hostName@"
fi

info "keys: GPG $uid, SSH $sshKey"
