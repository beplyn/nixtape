# shellcheck shell=bash
# rebuild [--host HOST] [--local] [--update] [THEME]: switch this machine to the flake.
# THEME is shared through the signed "theme" tag; --local neither reads nor sets it.
# --host builds another machine's system without switching to it. --update bumps the flake
# inputs and Neovim's plugins, and commits what changed ("updated: flake (nixpkgs, nur), nvim rocks",
# each input's old and new date in the body).

# the checkout /etc/nixos links to; DOTFILES overrides it
flake="${DOTFILES:-$(readlink -f /etc/nixos)}"
host="@hostName@"
# the running system's theme
running="@themeName@"
theme="$running"
cache="${XDG_CACHE_HOME:-$HOME/.cache}"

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
this=false
[ "$host" = "@hostName@" ] && this=true

# every theme, read once: theme/themes.toml through lib/themes.nix
themes="$(nix eval --json --file "$flake/lib/themes.nix")"
is_theme() { jq -e --arg t "$1" 'has($t)' <<< "$themes" >/dev/null; }

# no THEME: the one another machine shared, if it is a theme here
if ! $chosen && ! $local_only; then
  if git -C "$flake" fetch -q origin "+refs/tags/theme:refs/tags/theme" 2>/dev/null; then
    shared="$(git -C "$flake" tag -l --format='%(contents:subject)' theme)"
    if is_theme "$shared"; then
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
  theme="$(jq -r 'keys[] | select(startswith("catppuccin-"))' <<< "$themes" | shuf -n1)"
  [ -n "$theme" ] || { err "no catppuccin theme in theme/themes.toml"; exit 1; }
  info "catppuccin: ${theme#catppuccin-}"
fi
is_theme "$theme" || { err "no theme $theme in theme/themes.toml"; exit 1; }

# this machine's keys: `keys` makes or replaces them when one is missing, expired or revoked
if ! gpg --with-colons --list-secret-keys "=$uid" 2>/dev/null | grep -q '^sec:[^er]' || [ ! -e "$sshKey" ]; then
  keys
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
if $this; then
  # a system with no host secrets (the live ISO) fills in nothing here
  :
@hostSecrets@
fi


# profile picture for hyprlock and the greeter, desktops only
if @desktop@ && $this && [ ! -e "$HOME/.pfp" ]; then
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

# GRUB and LUKS show a wallpaper recoloured for the theme (lutgen), the bootwall input. A new
# one only with a new theme: the same picture keeps the boot builds cached
bootdir="$cache/bootwall"
mkdir -p "$bootdir"
if [ ! -e "$bootdir/boot.png" ]; then
  cp -f "$flake/bootwall/boot.png" "$bootdir/boot.png"
fi
if [ "$theme" != "$running" ]; then
  scheme="$(jq -r --arg t "$theme" '.[$t].scheme' <<< "$themes")"
  pick="$(find "$flake/wallpapers" -maxdepth 1 -type f \( -name '*.jpg' -o -name '*.png' \) | shuf -n1)"
  if [ -n "$pick" ] && lutgen apply -p "$scheme" -o "$bootdir/new.png" "$pick" >/dev/null 2>&1; then
    mv -f "$bootdir/new.png" "$bootdir/boot.png"
  else
    warn "boot wallpaper: keeping the last one"
  fi
fi

# new files the flake reads reach it (flakes see only what git knows); nothing else is staged,
# so a stray file elsewhere in the checkout never lands in the store
nixDirs=()
for d in flake.nix hosts lib modules packages scripts theme vars bootwall; do
  [ -e "$flake/$d" ] && nixDirs+=("$d")
done
git -C "$flake" add --intent-to-add -- "${nixDirs[@]}"

# nh: the build as a tree, then what changed (packages and versions), then the switch.
# Another host's system is only built.
nhArgs=("$flake" --hostname "$host-$theme" --override-input bootwall "path:$bootdir")
$update && nhArgs+=(--update)

# the flake's own inputs whose lock moved since HEAD, one per line:
# "name<TAB>old date<TAB>new date"; path inputs (bootwall) are left out
changed_inputs() {
  git -C "$flake" show HEAD:flake.lock 2>/dev/null \
    | jq -r --slurpfile new "$flake/flake.lock" '
        def at(lock; name): lock.nodes.root.inputs[name] as $id
          | if ($id | type) == "string" then lock.nodes[$id].locked // {} else {} end;
        def show: .lastModified // 0 | strftime("%Y.%m.%d");
        . as $old | $new[0] as $cur
        | $cur.nodes.root.inputs | keys[]
        | . as $name
        | at($old; $name) as $o | at($cur; $name) as $n
        | select($o != $n and ($n.type // "") != "path")
        | "\($name)\t\($o | show)\t\($n | show)"' || true
}

# --update after a good build: commits just flake.lock and rocks.toml, whatever else is staged.
# The subject names the inputs that moved, the body their old and new dates
commit_updates() {
  local paths=() parts=() inputs body=""
  if ! git -C "$flake" diff --quiet HEAD -- flake.lock; then
    paths+=(flake.lock)
    inputs=$(changed_inputs)
    if [ -n "$inputs" ]; then
      parts+=("flake ($(cut -f1 <<< "$inputs" | paste -sd, | sed 's/,/, /g'))")
      body=$(awk -F'\t' '{ printf "%s: %s -> %s\n", $1, $2, $3 }' <<< "$inputs")
    else
      parts+=(flake)
    fi
  fi
  if ! git -C "$flake" diff --quiet HEAD -- dotfiles/nvim/.config/nvim/rocks.toml; then
    paths+=(dotfiles/nvim/.config/nvim/rocks.toml); parts+=("nvim rocks")
  fi
  if [ ${#paths[@]} -eq 0 ]; then
    info "already up to date, nothing to commit"
    return
  fi
  local msg
  msg="updated: ${parts[0]}${parts[1]:+, ${parts[1]}}"
  if git -C "$flake" commit -q -m "$msg" ${body:+-m "$body"} -- "${paths[@]}"; then
    info "committed \"$msg\"; push it when you're ready"
  else
    warn "couldn't commit ${paths[*]}; commit them yourself"
  fi
}

if ! $this; then
  nh os build "${nhArgs[@]}"
  info "built $host-$theme; deploy it from that machine (rebuild there)"
  if $update; then commit_updates; fi
  exit 0
fi
nh os switch "${nhArgs[@]}"
# when the last manual switch was, for the greeting on auto-rebuild hosts
sudo install -Dm644 /dev/null /var/lib/rebuild/manual

# the dotfiles: stowed again and rendered in this theme (the programs came with the switch)
"$flake/dotfiles/install.sh" --no-nix --theme "$theme" || warn "dotfiles/install.sh failed; the dotfiles may be out of date"

# Neovim's plugins (rocks.toml): installed and removed to match, or with --update bumped
if @desktop@ && command -v nvim >/dev/null; then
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
  # a start with every plugin loaded (lua/check.lua): config errors show here, not in the editor
  if nvim_errors=$(timeout 120 nvim --headless --cmd 'let g:rocks_no_auto_sync = 1' \
    -c "lua require('check')" 2>&1 >/dev/null); then
    info "neovim starts without errors"
  else
    warn "neovim's config has errors:"
    # plugins' deprecation notices end without a newline: split them off, then drop them
    nvim_errors=${nvim_errors//for more information/for more information$'\n'}
    grep -v 'is deprecated' <<< "$nvim_errors" >&2 || true
  fi
fi

if $update; then commit_updates; fi

# a THEME for this machine becomes everyone's: the tag, signed like the commits
if $chosen && ! $local_only; then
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

# a new theme: a new random wallpaper in its colours (desktop hosts only)
if [ "$theme" != "$running" ] && command -v wallpaper >/dev/null; then
  wallpaper random || warn "wallpaper random failed, keeping the current wallpaper"
fi

# the greeter can't read homes: rendered ~/.pfp (or the snowflake) goes where it looks; desktops only
if @desktop@ && $this && command -v pfp >/dev/null && pfp; then
  sudo install -Dm644 "$cache/pfp.png" /var/lib/AccountsService/icons/@username@
fi
