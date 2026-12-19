#!/usr/bin/env bash
# fresh NixOS install: clone, pick host and theme, detect hardware, name disks, build.
# Works from a checkout or `curl | bash`. On the live ISO it also partitions a disk and installs
# onto it with nixos-install (docs/iso.md).
set -Eeuo pipefail
# a failing command inside $(...) stops the script too, not just the subshell
shopt -s inherit_errexit

# asked for under `curl | bash`; a checkout uses itself
REPO_URL="${REPO_URL:-}"
NIX_CONFIG="${NIX_CONFIG:-}"$'\n'"experimental-features = nix-command flakes"
export NIX_CONFIG

# sudo resets the environment, so pass the flakes setting through
sudo_nix() { sudo env NIX_CONFIG="$NIX_CONFIG" nix "$@"; }

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
# stops the whole install, also when called from inside $(...)
die() {
  printf '\033[1;31mxx\033[0m %s\n' "$*" >&2
  kill -TERM $$
  exit 1
}

trap 'warn "stopped at line $LINENO: $BASH_COMMAND (fix it and run this again)"' ERR
trap 'warn "stopped by you"; exit 130' INT
# die signals the main shell from inside $(...); exit with failure, not "terminated"
trap 'exit 1' TERM

# the host's files are snapshotted before they are edited; a failed run puts them back
snapshot=""
restore_host() {
  local rc=$?
  if (( rc != 0 )) && [[ -n "$snapshot" && -d "$snapshot" ]]; then
    rm -rf "$host_dir"
    cp -a "$snapshot/." "$host_dir/"
    warn "Put $host_dir back the way it was before this run."
  fi
  if [[ -n "$snapshot" ]]; then
    rm -rf "$snapshot"
  fi
}

# Read from the terminal so prompts still work under `curl | bash`.
ask() {
  local prompt="$1" default="${2:-}" reply
  read -r -p "$prompt" reply < /dev/tty || die "No answer: the terminal closed."
  printf '%s' "${reply:-$default}"
}

confirm() {
  local reply
  reply="$(ask "$1 " "$2")"
  [[ "$reply" =~ ^[Yy] ]]
}

# Pick one entry from a list, by number or by name.
choose() {
  local prompt="$1"; shift
  local options=("$@") i reply
  for i in "${!options[@]}"; do
    printf '  %d) %s\n' "$((i + 1))" "${options[$i]}" > /dev/tty
  done
  while true; do
    reply="$(ask "$prompt")"
    if [[ "$reply" =~ ^[0-9]+$ ]] && (( reply >= 1 && reply <= ${#options[@]} )); then
      printf '%s' "${options[$((reply - 1))]}"; return
    fi
    for i in "${options[@]}"; do
      [[ "$reply" == "$i" ]] && { printf '%s' "$i"; return; }
    done
    warn "Not a valid choice: $reply" > /dev/tty
  done
}

# need COMMAND [HINT]: stop early when a required program is missing
need() {
  command -v "$1" > /dev/null || die "$1 is not installed${2:+ ($2)}"
}

# a temporary tool from nixpkgs when it's not installed: ensure_tool COMMAND PACKAGE
ensure_tool() {
  command -v "$1" > /dev/null && return 0
  info "$1 not found, fetching a temporary one from the Nix store"
  local out=""
  # nix's own error is shown above; an empty result is handled below
  out="$(nix build --no-link --print-out-paths "nixpkgs#$2" | head -n1)" || true
  [[ -n "$out" && -x "$out/bin/$1" ]] \
    || die "Could not get $1 from nixpkgs (is there a network connection?)"
  PATH="$out/bin:$PATH"
  export PATH
}

ensure_git() {
  command -v git > /dev/null && return 0
  info "git not found, fetching a temporary one from the Nix store"
  local git_bin="" out=""
  if command -v nix-shell > /dev/null; then
    git_bin="$(nix-shell -p git --run 'command -v git' 2> /dev/null | tail -n1)" || true
  fi
  if [[ ! -x "$git_bin" ]]; then
    out="$(nix build --no-link --print-out-paths nixpkgs#git | head -n1)" || true
    if [[ -n "$out" ]]; then
      git_bin="$out/bin/git"
    fi
  fi
  [[ -x "$git_bin" ]] || die "Could not get git from nixpkgs (is there a network connection?)"
  PATH="$(dirname "$git_bin"):$PATH"
  export PATH
}

# edit a host's default.nix: the line goes after networking.hostName
insert_after_hostname() {
  local file="$1" line="$2"
  grep -q 'networking\.hostName' "$file" \
    || die "$file has no networking.hostName line to add '$line' after"
  sed -i "/networking\.hostName/a\\  $line" "$file"
}

[[ $EUID -ne 0 ]] || die "Run this as your normal user, not root (sudo is used where needed)."
[[ -n "${HOME:-}" ]] || die "HOME is not set"
user_name="${USER:-$(id -un)}"

# every question is asked on the terminal, so there has to be one
(: < /dev/tty) 2> /dev/null \
  || die "No terminal to ask on. Run this from a terminal, not from a script or a cron job."

need sudo
need nix "the Nix package manager; the NixOS installer has it"

# ask for the sudo password once now, not in the middle of the build
info "sudo is needed for the hardware scan, the partition names, /etc/nixos and the build."
sudo -v || die "sudo failed (wrong password, or your user cannot use sudo)."

ensure_git
ensure_tool yq yq-go

# --- 0. The live ISO: a disk to install onto (docs/iso.md) -----------------

# iso/default.nix leaves this marker; an installed NixOS installs onto itself instead
live=false
[[ -e /etc/nixtape-live ]] && live=true
# where the new system is mounted on the live ISO; empty on an installed NixOS
target_root=""
if $live; then
  target_root=/mnt
  info "This is the live ISO: the install goes onto a disk you pick, which is erased."
  findmnt "$target_root" > /dev/null && die "Something is already mounted at $target_root; unmount it first (sudo umount -R $target_root)."

  # every disk but the stick this runs from
  medium="$(findmnt -nvo SOURCE /iso 2> /dev/null || true)"
  medium_disk=""
  if [[ -n "$medium" ]]; then
    medium_disk="/dev/$(lsblk -ndo PKNAME "$medium" 2> /dev/null || true)"
  fi
  disks=()
  while read -r dev size model; do
    [[ "$dev" == "$medium_disk" ]] && continue
    disks+=("$dev  $size  ${model:-?}")
  done < <(lsblk -dpno NAME,SIZE,MODEL,TYPE | awk '$NF == "disk" { $NF = ""; print }')
  (( ${#disks[@]} )) || die "No disk to install onto (only the stick this runs from)."

  echo
  info "Which disk? Everything on it is erased."
  disk="$(choose "Disk: " "${disks[@]}")"
  disk="${disk%% *}"
  [[ -b "$disk" ]] || die "$disk is not a disk."
  lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS "$disk" > /dev/tty
  [[ "$(ask "Type $disk to erase it and go on: ")" == "$disk" ]] || die "Not erased; nothing was changed."

  # another disk with these names would make /dev/disk/by-partlabel ambiguous at boot
  others="$(lsblk -nrpo NAME,PKNAME,PARTLABEL | awk -v d="$disk" '$2 != d && $3 ~ /^nixtape-/ { print $1 " (" $3 ")" }')"
  [[ -z "$others" ]] || die "Other disks have nixtape partitions: $others. Rename or wipe them first (sfdisk --part-label)."

  if confirm "Encrypt the disk (LUKS, a passphrase at every boot)? [Y/n]" y; then
    encrypted=1
    root_label=nixtape-crypt
  else
    encrypted=0
    root_label=nixtape-root
  fi
  fstype=ext4

  # the partition names are the ones the config mounts (docs/disks.md)
  info "Partitioning $disk: a 1 GiB EFI partition, the rest for /"
  sudo swapoff -a || true
  sudo wipefs -af "$disk" > /dev/null
  sudo sgdisk --zap-all "$disk" > /dev/null
  sudo sgdisk -n1:0:+1G -t1:ef00 -c1:nixtape-boot -n2:0:0 -t2:8300 -c2:"$root_label" "$disk" > /dev/null \
    || die "Partitioning $disk failed (see above)."
  sudo partprobe "$disk" || true
  sudo udevadm settle
  boot_part=/dev/disk/by-partlabel/nixtape-boot
  root_part="/dev/disk/by-partlabel/$root_label"
  [[ -e "$boot_part" && -e "$root_part" ]] || die "The new partitions did not show up; reboot the stick and run this again."

  sudo mkfs.fat -F 32 -n BOOT "$boot_part" > /dev/null || die "Formatting the EFI partition failed."
  root_dev="$root_part"
  if (( encrypted )); then
    info "Pick the disk passphrase (asked twice)"
    # shellcheck disable=SC2024 # the terminal is read as you, which is the point
    until sudo cryptsetup luksFormat --type luks2 --batch-mode --verify-passphrase "$root_part" < /dev/tty; do
      warn "That didn't work; try again."
    done
    info "Unlocking it (the passphrase once more)"
    # shellcheck disable=SC2024 # the terminal is read as you, which is the point
    until sudo cryptsetup open "$root_part" cryptroot < /dev/tty; do
      warn "Wrong passphrase; try again."
    done
    root_dev=/dev/mapper/cryptroot
  fi
  sudo mkfs.ext4 -q -F -L nixos "$root_dev" || die "Formatting / failed."
  sudo mount "$root_dev" "$target_root" || die "Mounting / at $target_root failed."
  sudo mkdir -p "$target_root/boot"
  sudo mount -o fmask=0077,dmask=0077 "$boot_part" "$target_root/boot" || die "Mounting the EFI partition failed."
  info "$disk is ready and mounted at $target_root"

  # the checkout is yours, as it will be on the new system
  sudo mkdir -p "$target_root$HOME"
  sudo chown "$(id -u):$(id -g)" "$target_root$HOME"
fi

# --- 1. Get the repo into ~/Projects/.config/<reponame> ---------------------

# the checkout this runs from; empty under `curl | bash`
src=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "$(dirname "${BASH_SOURCE[0]}")/flake.nix" ]]; then
  src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [[ -z "$src" && -z "$REPO_URL" ]]; then
  REPO_URL="$(ask "Repo to install from (https URL of your nixtape repo): ")"
  REPO_URL="${REPO_URL// /}"
  [[ -n "$REPO_URL" ]] || die "No repo given"
  [[ "$REPO_URL" =~ ^(https?://|ssh://|git@|file://) ]] \
    || die "'$REPO_URL' does not look like a git URL (expected https://...)"
fi
# config repos live together here (on the new disk, from the live ISO)
repos_dir="$target_root$HOME/Projects/.config"
repo_dir="$repos_dir/$(basename "${src:-${REPO_URL%.git}}")"

if $live; then
  # the newest commit, not the ISO's copy (which has no git history); the copy without a network
  url="$REPO_URL"
  if [[ -z "$url" ]]; then
    url="$(yq -p toml '.repo // ""' "$src/vars/vars.toml")" || url=""
  fi
  mkdir -p "$repos_dir" || die "Cannot create $repos_dir."
  info "Cloning $url to $repo_dir"
  if ! git clone --quiet "$url" "$repo_dir"; then
    rm -rf "$repo_dir"
    [[ -n "$src" ]] || die "Cloning $url failed (no network?)."
    warn "Cloning $url failed (no network?); installing the ISO's own copy, without its history"
    cp -a "$src" "$repo_dir" || die "Copying $src to $repo_dir failed."
    git -C "$repo_dir" init --quiet
    git -C "$repo_dir" remote add origin "$url"
    git -C "$repo_dir" add -A
    git -C "$repo_dir" -c user.name=nixtape -c user.email=nixtape@localhost commit --quiet -m "nixtape from the live ISO"
  fi
elif [[ "$src" == "$repo_dir" ]]; then
  info "Running from $repo_dir, nothing to copy"
elif [[ -e "$repo_dir" ]]; then
  [[ -f "$repo_dir/flake.nix" ]] || die "$repo_dir exists but is not this repo; move it out of the way first."
  warn "$repo_dir already exists, using it as is"
elif [[ -n "$src" ]]; then
  info "Copying $src to $repo_dir"
  mkdir -p "$repos_dir" || die "Cannot create $repos_dir."
  cp -a "$src" "$repo_dir" || die "Copying $src to $repo_dir failed."
else
  info "Cloning $REPO_URL to $repo_dir"
  mkdir -p "$repos_dir" || die "Cannot create $repos_dir."
  git clone "$REPO_URL" "$repo_dir" \
    || { rm -rf "$repo_dir"; die "Cloning $REPO_URL failed (wrong URL, or no network?)."; }
fi

cd "$repo_dir" || die "Cannot enter $repo_dir"
[[ -f flake.nix ]] || die "No flake.nix in $repo_dir; this is not the nixtape repo."

# --- 2. Host and theme ------------------------------------------------------

mapfile -t hosts < <(find hosts -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)
# only a directory with a default.nix is a host
valid_hosts=()
for h in "${hosts[@]}"; do
  [[ -f "hosts/$h/default.nix" ]] && valid_hosts+=("$h")
done
hosts=("${valid_hosts[@]}")
(( ${#hosts[@]} )) || die "No hosts found in $repo_dir/hosts (each needs a default.nix)."

# Themes are the attribute names of lib/themes.nix.
themes_out="$(nix eval --raw --file lib/themes.nix \
  --apply 't: builtins.concatStringsSep "\n" (builtins.attrNames t)')" \
  || die "Could not read the themes from lib/themes.nix (error above)."
mapfile -t themes <<< "$themes_out"
(( ${#themes[@]} )) && [[ -n "${themes[0]}" ]] || die "No themes found in lib/themes.nix."

echo
info "Which host is this machine?"
host="$(choose "Host: " "${hosts[@]}")"
echo
info "Which theme?"
theme="$(choose "Theme: " "${themes[@]}")"

host_dir="hosts/$host"
[[ -f "$host_dir/default.nix" ]] || die "$host_dir/default.nix is missing."

# --- 2b. Whose machines: vars/vars.toml (docs/vars.md) ---------------------

[[ -f vars/vars.toml ]] || die "vars/vars.toml is missing from the repo."
user="$(yq -p toml '.username // ""' vars/vars.toml)" \
  || die "vars/vars.toml is not valid TOML."
[[ -n "$user" ]] || die "vars/vars.toml has no username."

[[ "$user_name" == "$user" ]] || warn "You are '$user_name', but the config sets up the user '$user'."

# unfree.enable (on by default) lives in the host's default.nix
echo
snapshot="$(mktemp -d)"
cp -a "$host_dir/." "$snapshot/"
trap restore_host EXIT
sed -i '/^\s*unfree\.enable\s*=/d' "$host_dir/default.nix"
if confirm "Allow the unfree software in the repo (claude-code, MS Office fonts, Steam)? [Y/n]" y; then
  info "Unfree software allowed"
else
  insert_after_hostname "$host_dir/default.nix" "unfree.enable = false;"
  info "Unfree software left out"
fi

# --- 3. Hardware: detected, and disks by fixed names (docs/disks.md) -------

# no UUIDs: nixos-facter's report picks the drivers, and the boot partitions get the GPT names
# the config mounts, so a reformatted disk needs only this step again
echo
info "Scanning this machine's hardware (nixos-facter)"
bash scripts/hardware-report "$host" || die "The hardware scan failed (see above)."
git add "$host_dir/facter.json"

# the live ISO named them when it partitioned the disk
if ! $live; then
  info "Naming the boot partitions (only their GPT names change, no data is touched)"
  layout="$(sudo bash scripts/disk-labels)" \
    || die "Could not name the boot partitions (see above); set fileSystems in $host_dir/default.nix by hand for this layout."
  encrypted="$(sed -n 's/^encrypted=//p' <<< "$layout")"
  fstype="$(sed -n 's/^fstype=//p' <<< "$layout")"
  [[ -n "$encrypted" && -n "$fstype" ]] || die "disk-labels gave no layout (got: $layout)"
fi

sed -i '/^\s*\(encryption\.\(enable\|device\)\|disks\.rootFsType\)\s*=/d' "$host_dir/default.nix"
if [[ "$encrypted" == 1 ]]; then
  info "LUKS root, using the themed unlock prompt"
else
  insert_after_hostname "$host_dir/default.nix" "encryption.enable = false;"
  info "No LUKS, disabling the encryption module"
fi
if [[ "$fstype" != ext4 ]]; then
  insert_after_hostname "$host_dir/default.nix" "disks.rootFsType = \"$fstype\";"
  info "Root filesystem: $fstype"
fi

# --- 4. Link /etc/nixos -----------------------------------------------------

if $live; then
  # the new system's own, pointing at the checkout as it will be seen from there
  sudo mkdir -p "$target_root/etc"
  sudo ln -sfn "${repo_dir#"$target_root"}" "$target_root/etc/nixos" \
    || die "Could not link $target_root/etc/nixos."
  info "Linked /etc/nixos -> ${repo_dir#"$target_root"} on the new system"
elif [[ "$(readlink /etc/nixos || true)" == "$repo_dir" ]]; then
  info "/etc/nixos already links to $repo_dir"
else
  if [[ -L /etc/nixos ]]; then
    sudo rm /etc/nixos || die "Could not remove the old /etc/nixos link."
  elif [[ -e /etc/nixos ]]; then
    backup="/etc/nixos.bak-$(date +%Y%m%d-%H%M%S)"
    sudo mv /etc/nixos "$backup" || die "Could not move the old /etc/nixos to $backup."
    info "Moved the old /etc/nixos to $backup"
  fi
  sudo ln -s "$repo_dir" /etc/nixos || die "Could not link /etc/nixos -> $repo_dir."
  info "Linked /etc/nixos -> $repo_dir"
fi

target="$host-$theme"

# a wrong host or theme shows up here, before a long build
sudo_nix eval "$repo_dir#nixosConfigurations.$target.config.networking.hostName" > /dev/null \
  || die "$target is not in the flake; check the hosts/ directory and lib/themes.nix (error above)."

echo
# switching live from the installer fails; install for the next boot
built=false
if $live; then
  confirm "Install $target onto $disk? [Y/n]" y || die "Not installed; $disk is partitioned and mounted at $target_root, run this again."
  info "Installing $target (nixos-install)"
  sudo env NIX_CONFIG="$NIX_CONFIG" nixos-install --root "$target_root" --no-root-passwd --no-channel-copy \
    --flake "$repo_dir#$target" \
    || die "nixos-install of $target failed (error above). Fix it and run this script again."

  # the account was made by the install: the checkout becomes its, and it gets a password
  uid="$(sudo nixos-enter --root "$target_root" -c "id -u $user" | tail -n1)"
  gid="$(sudo nixos-enter --root "$target_root" -c "id -g $user" | tail -n1)"
  [[ "$uid" =~ ^[0-9]+$ && "$gid" =~ ^[0-9]+$ ]] || die "The new system has no user $user."
  sudo chown -R "$uid:$gid" "$target_root$HOME"
  sudo chmod 700 "$target_root$HOME"
  info "Pick the password for $user"
  # shellcheck disable=SC2024 # the terminal is read as you, which is the point
  until sudo nixos-enter --root "$target_root" -c "passwd $user" < /dev/tty; do
    warn "That didn't work; try again."
  done
  info "Installed $target onto $disk"
  built=true
elif confirm "Build $target and install it for the next boot? [Y/n]" y; then
  info "Building $target"
  system="$(sudo_nix build --no-link --print-out-paths \
    "$repo_dir#nixosConfigurations.$target.config.system.build.toplevel")" \
    || die "Build of $target failed (error above). Fix it and run this script again."
  [[ -n "$system" && -x "$system/bin/switch-to-configuration" ]] \
    || die "The build did not give a system to install (got: '$system')."
  sudo env NIX_CONFIG="$NIX_CONFIG" nix-env -p /nix/var/nix/profiles/system --set "$system" \
    || die "Could not set the system profile to $system."
  sudo "$system/bin/switch-to-configuration" boot \
    || die "Installing $system for boot failed (error above). Run this script again to retry."
  info "Installed $system"
  built=true
else
  info "Later, run: sudo nixos-rebuild boot --flake /etc/nixos#$target"
fi

# the edits are final from here on: a later failure must not undo them
snapshot=""

# keys, host secrets (rebuild.secrets) and ~/.pfp come from rebuild, not from here
secrets=()
# shellcheck disable=SC2016 # nix expression, not shell
if secrets_out="$(sudo_nix eval --raw "$repo_dir#nixosConfigurations.$target.config.rebuild.secrets" \
  --apply 's: builtins.concatStringsSep "\n" (map (p: "${p}: ${s.${p}.description}") (builtins.attrNames s))' \
  2> /dev/null)"; then
  while IFS= read -r line; do
    if [[ -n "$line" ]]; then
      secrets+=("$line")
    fi
  done <<< "$secrets_out"
else
  warn "Could not list the secrets of $target; rebuild will still ask for what it needs."
fi

echo
info "After the reboot, run \`rebuild\` to set up the GPG and SSH keys and switch to $target."
if (( ${#secrets[@]} )); then
  warn "$host needs these secrets; rebuild asks for them, and their services fail until then:"
  printf '     %s\n' "${secrets[@]}"
fi

if [[ -n "$(git status --porcelain)" ]]; then
  # git from the live ISO would trip over the new owner
  $live && git config --global --add safe.directory "$repo_dir"
  echo
  info "The repo has changes from this install; commit them when you're ready:"
  git status --short
fi

if $built; then
  echo
  $live && info "Take the stick out when the screen goes dark."
  if confirm "Reboot now? [Y/n]" y; then
    if $live; then
      sudo umount -R "$target_root" || true
      sudo cryptsetup close cryptroot 2> /dev/null || true
    fi
    sudo reboot
  else
    info "Reboot when you're ready to start $target."
  fi
fi
