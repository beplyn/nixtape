# shellcheck shell=bash
# the checkout /etc/nixos links to; DOTFILES overrides it
flake="${DOTFILES:-$(readlink -f /etc/nixos)}"
host="@hostName@"
theme="@themeName@"
cache="${XDG_CACHE_HOME:-$HOME/.cache}"
# per-host identities, kept in ~/.ssh and the gpg keyring, never in the repo
uid="@username@ (@hostName@) <@email@>"
sshKey="$HOME/.ssh/id_ed25519"

# nerd font glyphs: info, warning, error, secret and yes/no prompts
info() { printf '\e[34m\e[0m %s\n' "$*"; }
warn() { printf '\e[33m\e[0m %s\n' "$*" >&2; }
err() { printf '\e[31m\e[0m %s\n' "$*" >&2; }
upload() { printf '\e[36m\e[0m %s\n' "$*"; }
key=$'\e[35m'""$'\e[0m'
ask=$'\e[35m'""$'\e[0m'

# a failed command (also inside functions) names itself and its line, then stops
set -E
trap 'err "stopped at line $LINENO: $BASH_COMMAND (fix it and run rebuild again)"' ERR
trap 'err "stopped by you"; exit 130' INT

# rebuild [--host HOST] [--local] [--update] [THEME]; keys, secrets and vars stay with this
# machine. THEME is shared through the signed "theme" tag; --local neither reads nor sets it.
# --update bumps the flake inputs and Neovim's plugins; it never commits.
chosen=false
local_only=false
update=false
while (( $# )); do
  case "$1" in
    -H | --host) host="${2:?--host needs a name}"; shift 2 ;;
    --host=*) host="${1#--host=}"; shift ;;
    -l | --local) local_only=true; shift ;;
    -u | --update) update=true; shift ;;
    -h | --help) echo "usage: rebuild [--host HOST] [--local] [--update] [THEME]"; exit 0 ;;
    -*) err "unknown option: $1"; exit 2 ;;
    *) theme="$1"; chosen=true; shift ;;
  esac
done
[ -f "$flake/hosts/$host/default.nix" ] || { err "no host $host in $flake/hosts"; exit 1; }

# no THEME: the one another machine shared, if it is a theme here
if ! $chosen && ! $local_only; then
  if git -C "$flake" fetch -q origin "+refs/tags/theme:refs/tags/theme" 2>/dev/null; then
    shared="$(git -C "$flake" tag -l --format='%(contents:subject)' theme)"
    if [[ "$shared" =~ ^[a-z0-9-]+$ ]] \
      && [ "$(nix eval --impure --expr "builtins.hasAttr \"$shared\" (import $flake/lib/themes.nix)")" = true ]; then
      [ "$shared" = "$theme" ] || info "shared theme: $shared"
      theme="$shared"
    else
      warn "the theme tag says \"$shared\", which isn't a theme here; keeping $theme"
    fi
  else
    warn "no shared theme to fetch; keeping $theme"
  fi
fi

# "catppuccin" as the argument: one of the catppuccin-* variants, at random (not the base one)
if [ "$theme" = catppuccin ]; then
  pool="$(nix eval --raw --impure --expr "let t = import $flake/lib/themes.nix; in builtins.concatStringsSep \"\\n\" (builtins.filter (n: builtins.match \"catppuccin-.*\" n != null) (builtins.attrNames t))")"
  theme="$(printf '%s\n' "$pool" | shuf -n1)"
  [ -n "$theme" ] || { err "no catppuccin theme found in lib/themes.nix"; exit 1; }
  info "catppuccin: ${theme#catppuccin-}"
fi

# read_hidden VAR PROMPT: read -s with a * per character; backspace works
read_hidden() {
  local -n into="$1"
  local ch
  into=
  printf '%s' "$2" >&2
  while IFS= read -rsn1 ch; do
    case "$ch" in
      '') break ;;
      $'\x7f' | $'\b')
        if [ -n "$into" ]; then
          into="${into%?}"
          printf '\b \b' >&2
        fi
        ;;
      *)
        into+="$ch"
        printf '*' >&2
        ;;
    esac
  done
  echo >&2
}

if [ "$(id -un)" != "@username@" ]; then
  err "run rebuild as @username@, not $(id -un)"
  exit 1
fi

# an expired or revoked key is replaced, not renewed
for fpr in $(gpg --with-colons --list-secret-keys "=$uid" 2>/dev/null \
    | awk -F: '$1 == "sec" { dead = ($2 == "e" || $2 == "r") } $1 == "fpr" && dead { print $10; dead = 0 }' || true); do
  warn "GPG key $fpr for $uid expired or revoked, replacing it."
  gpg --batch --yes --delete-secret-and-public-key "$fpr"
done

# gpg's "No secret key" means none; any other failure (a lock, say) must not make a second one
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
  # via stdin, keeps it out of argv; an empty one leaves the key unprotected
  printf '%s' "$pass" | gpg --batch --pinentry-mode loopback --passphrase-fd 0 \
    --quick-generate-key "$uid" ed25519 sign 6m
  unset pass pass2
  upload "Upload the output of \`gpg --armor --export '=$uid'\` to @forgejoHost@."
fi

# exactly one signing key per machine: this host's newest. Others of ours (an
# old host name, a second key for this one) are offered for removal; only the
# secret half goes, the public key stays so old signatures still verify.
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
  # an older key: only its comment is changed
  ssh-keygen -q -c -f "$sshKey" -C "@username@@@hostName@"
fi

# pick PROMPT [FIND TESTS...]: fzf a file under ~ or a USB stick, empty on Esc
# (|| true: find gets SIGPIPE when fzf exits)
pick() {
  local prompt="$1"; shift
  find "$HOME" "/run/media/@username@" -name '.*' -prune -o -type f "$@" -print 2>/dev/null \
    | fzf --prompt "$prompt  " || true
}

# rebuild.secrets: root-only, never in git; delete one to be asked again
restart=()
# shellcheck disable=SC2329 # no calls on hosts without secrets
host_secret() {
  local path="$1" what="$2" prefix="$3" kind="$4" units="$5" value
  sudo test -s "$path" && return
  # umask reaches sudo, so new dirs are 0700
  (umask 077 && sudo mkdir -p "${path%/*}")
  if [ "$kind" = file ]; then
    value="$(pick "File with the $what for $path (Esc: skip)")"
    if [ -z "$value" ]; then
      warn "$path still missing"
      return
    elif [ ! -r "$value" ]; then
      err "$value is not readable, $path still missing"
      return
    fi
    sudo install -m 0400 -o root -g root "$value" "$path"
  else
    read_hidden value "$key $what for $path (empty to skip): "
    if [ -z "$value" ]; then
      warn "$path still missing"
      return
    fi
    # via stdin, keeps it out of argv
    printf '%s%s\n' "$prefix" "$value" | sudo install -m 0400 -o root -g root /dev/stdin "$path"
  fi
  if [ -n "$units" ]; then
    # shellcheck disable=SC2206 # space-separated unit names
    restart+=($units)
  fi
}
# this machine's secrets only; an override host has its own
if [ "$host" = "@hostName@" ]; then
@hostSecrets@
fi

# profile picture for hyprlock and the greeter, desktops only
if @desktop@ && [ ! -e "$HOME/.pfp" ]; then
  pic="$(pick 'Profile picture for ~/.pfp (Esc: snowflake)' \
    \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \))"
  if [ -n "$pic" ]; then
    if magick identify "${pic}[0]" >/dev/null 2>&1; then
      cp -f "$pic" "$HOME/.pfp"
    else
      err "$pic is not a readable image, ~/.pfp unchanged"
    fi
  fi
fi

# a random wallpaper for GRUB and LUKS, recoloured for this theme the way the
# desktop's is (lutgen); the boot builds take it as the bootwall input
bootdir="$HOME/.cache/bootwall"
mkdir -p "$bootdir"
if [ ! -e "$bootdir/boot.png" ]; then
  cp -f "$flake/bootwall/boot.png" "$bootdir/boot.png"
fi
scheme="$(nix eval --raw --impure --expr "(import $flake/lib/themes.nix).$theme.scheme" 2>/dev/null || true)"
pick="$(find "$flake/wallpapers" -maxdepth 1 -type f \( -name '*.jpg' -o -name '*.png' \) | shuf -n1)"
if [ -n "$scheme" ] && [ -n "$pick" ] && lutgen apply -p "$scheme" -o "$bootdir/new.png" "$pick" >/dev/null 2>&1; then
  mv -f "$bootdir/new.png" "$bootdir/boot.png"
else
  warn "boot wallpaper: keeping the last one"
fi

# new files reach the flake; nothing else gets staged
git -C "$flake" add --intent-to-add .
# nh: the build as a tree, then what changed (packages and versions), then the switch
switch=(nh os switch "$flake" --hostname "$host-$theme" --override-input bootwall "path:$bootdir")
$update && switch+=(--update)
"${switch[@]}"
# when the last manual switch was, for the greeting on auto-rebuild hosts
sudo install -Dm644 /dev/null /var/lib/rebuild/manual

# the dotfiles: stowed again and rendered in this theme (the programs came with the switch)
if [ "$host" = "@hostName@" ]; then
  "$flake/dotfiles/install.sh" --no-nix --theme "$theme" || warn "dotfiles/install.sh failed; the dotfiles may be out of date"
fi

# Neovim's plugins (rocks.toml): installed and removed to match, or with --update bumped
if @desktop@ && [ "$host" = "@hostName@" ] && command -v nvim >/dev/null; then
  if $update; then
    rocks="require('rocks.operations').update(done, { skip_prompts = true })"
  else
    rocks="require('rocks.operations').sync(nil, done)"
  fi
  # g:rocks_no_auto_sync: init.lua's own sync at start would race this one
  if timeout 900 nvim --headless --cmd 'let g:rocks_no_auto_sync = 1' \
    -c "lua local function done() vim.schedule(function() vim.cmd('qa!') end) end; $rocks" >/dev/null 2>&1; then
    info "neovim plugins match rocks.toml"
  else
    warn "neovim plugins: the sync failed or timed out; run :Rocks sync in nvim"
  fi
fi

if $update; then
  info "updated; review and commit these:"
  git -C "$flake" status --short -- flake.lock dotfiles/nvim/.config/nvim
fi

# a THEME for this machine becomes everyone's: the tag, signed like the commits
if $chosen && ! $local_only && [ "$host" = "@hostName@" ]; then
  if git -C "$flake" tag -f -s -m "$theme" theme >/dev/null \
    && git -C "$flake" push -qf origin refs/tags/theme; then
    info "shared $theme with the other machines"
  else
    warn "couldn't share $theme; the other machines keep theirs"
  fi
fi

# units that were waiting on a new secret
if [ ${#restart[@]} -gt 0 ]; then
  sudo systemctl restart "${restart[@]}" || err "restarting ${restart[*]} failed, see journalctl"
fi

# new random wallpaper in the theme's colours (desktop hosts only)
if command -v wallpaper >/dev/null; then
  wallpaper random || warn "wallpaper random failed, keeping the current wallpaper"
fi

# the greeter's avatar is ~/.pfp; it can't read homes, so the rebuild copies it
if [ -r "$HOME/.pfp" ]; then
  sudo install -Dm644 "$HOME/.pfp" "/var/lib/AccountsService/icons/@username@"
fi

# rendered ~/.pfp (or the snowflake) for the greeter, which can't read homes
if command -v pfp >/dev/null && pfp; then
  sudo install -Dm644 "$cache/pfp.png" /var/lib/AccountsService/icons/@username@
fi
