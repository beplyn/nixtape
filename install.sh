#!/usr/bin/env bash
# install.sh: put a nixtape host on a machine (docs/install.md).
#   From the NixOS installer (nixos.org's ISO on a USB stick): erases the disk you pick,
#   partitions it and runs nixos-install onto it.
#   On an installed NixOS: builds the host and installs it there for the next boot.
# Every question comes first and the host is evaluated before anything changes; one last
# confirmation, then the work. Run it again after a failure: a disk an earlier run prepared is
# used again, not erased. Works from a checkout or `curl -fsSL <url> | bash -s -- [OPTIONS]`.
#   --dry-run    ask, scan and evaluate, then stop; no disk, file or system is changed
#   --repo URL   the repo to install from (default: the checkout this runs from, or asked)
set -Eeuo pipefail
# a failing command inside $(...) stops the script too, not just the subshell
shopt -s inherit_errexit

REPO_URL="${REPO_URL:-}"
dry_run=false
while (( $# )); do
  case "$1" in
    --dry-run) dry_run=true ;;
    --repo) REPO_URL="${2:?--repo needs a URL}"; shift ;;
    --repo=*) REPO_URL="${1#--repo=}" ;;
    -h | --help) sed -n '2,10s/^# \{0,1\}//p' "${BASH_SOURCE[0]:-/dev/null}" 2> /dev/null || true; exit 0 ;;
    *) printf 'install.sh: unknown option %s (try --help)\n' "$1" >&2; exit 2 ;;
  esac
  shift
done

NIX_CONFIG="${NIX_CONFIG:-}"$'\n'"experimental-features = nix-command flakes"
export NIX_CONFIG

# everything this run prints, for when it goes wrong; copied onto the new system at the end
log="/tmp/nixtape-install-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$log") 2>&1

info() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
# stops the whole install, also when called from inside $(...)
die() {
  printf '\033[1;31mxx\033[0m %s\n' "$*" >&2
  printf '   The whole run is in %s.\n' "$log" >&2
  kill -TERM $$
  exit 1
}

trap 'warn "stopped at line $LINENO: $BASH_COMMAND (the log: $log)"' ERR
trap 'warn "stopped by you"; exit 130' INT
# die signals the main shell from inside $(...); exit with failure, not "terminated"
trap 'exit 1' TERM

# sudo resets the environment, so pass the nix settings through
sudo_nix() { sudo env NIX_CONFIG="$NIX_CONFIG" nix "$@"; }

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

# run a command that changes something; --dry-run only shows it
act() {
  if $dry_run; then
    printf '   would run: %s\n' "$*"
  else
    "$@"
  fi
}

# retry DESCRIPTION COMMAND...: a long step that fails for passing reasons (a dropped network,
# a cache timing out) is offered again instead of losing the run
retry() {
  local what="$1"; shift
  until "$@"; do
    warn "$what failed (the error is above, and in $log)."
    confirm "Try it again? [Y/n]" y || die "$what failed. Fix it and run install.sh again; it carries on from here."
  done
}

need() {
  command -v "$1" > /dev/null || die "$1 is not installed${2:+ ($2)}"
}

# a temporary tool from nixpkgs when it's not installed: ensure_tool COMMAND PACKAGE
ensure_tool() {
  command -v "$1" > /dev/null && return 0
  info "$1 not found, fetching a temporary one from the Nix store"
  local out=""
  out="$(nix build --no-link --print-out-paths "nixpkgs#$2" | head -n1)" || true
  [[ -n "$out" && -x "$out/bin/$1" ]] \
    || die "Could not get $1 from nixpkgs (is there a network connection?)"
  PATH="$out/bin:$PATH"
  export PATH
}

# edit a host's default.nix: the line goes after networking.hostName
insert_after_hostname() {
  local file="$1" line="$2"
  grep -q 'networking\.hostName' "$file" \
    || die "$file has no networking.hostName line to add '$line' after"
  sed -i "/networking\.hostName/a\\  $line" "$file"
}

# wait_for PATH...: udev makes the by-partlabel links a moment after the partition table changes
wait_for() {
  local i p missing
  for i in $(seq 1 20); do
    missing=""
    for p in "$@"; do [[ -e "$p" ]] || missing="$p"; done
    [[ -z "$missing" ]] && return 0
    sudo udevadm settle 2> /dev/null || true
    sleep 0.5
  done
  return 1
}

# --- 0. Where this runs ------------------------------------------------------

[[ $EUID -ne 0 ]] || die "Run this as a normal user, not root (sudo is used where needed). On the installer that's the nixos user."
[[ -n "${HOME:-}" ]] || die "HOME is not set"
user_name="${USER:-$(id -un)}"

# every question is asked on the terminal, so there has to be one
(: < /dev/tty) 2> /dev/null \
  || die "No terminal to ask on. Run this from a terminal, not from a script or a cron job."

# nixos.org's installer images say so in os-release; anything else installs onto itself
variant="$( . /etc/os-release 2> /dev/null && printf '%s' "${VARIANT_ID:-}")" || variant=""
installer=false
if [[ "$variant" == installer ]]; then
  installer=true
elif [[ ! -e /etc/NIXOS ]]; then
  die "This isn't NixOS. Boot the NixOS installer from a USB stick (nixos.org/download), or on another Linux use dotfiles/install.sh for the dotfiles alone."
fi
# where the new system is mounted from the installer; empty on an installed NixOS
target_root=""
$installer && target_root=/mnt

need sudo
need nix "the Nix package manager; NixOS has it"
$installer && need nixos-install "the NixOS installer has it"

$dry_run && info "Dry run: questions, the hardware scan and the evaluation only; nothing is changed."
info "The log of this run: $log"
info "sudo is needed for the hardware scan$($installer && printf ', the disk' || printf ', the partition names'), /etc/nixos and the install."
sudo -v || die "sudo failed (wrong password, or your user cannot use sudo)."

if $installer; then
  [[ -d /sys/firmware/efi ]] \
    || die "The stick booted in legacy BIOS mode; these hosts boot with UEFI. Pick the stick's UEFI entry in the firmware's boot menu."
  # nixpkgs, the inputs and the build all come over the network
  if ! curl -fsS --max-time 15 -o /dev/null https://cache.nixos.org/nix-cache-info; then
    die "No network: cache.nixos.org can't be reached. Connect first: a cable, or Wi-Fi with \`nmtui\` (graphical installer: the network icon), then run this again."
  fi
  mem_kb="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo)"
  # the flake's inputs are fetched into the installer's store, which is in RAM
  (( mem_kb >= 3500000 )) || warn "This machine has under 4 GB of RAM; fetching the flake's inputs into the installer may run out."
fi

ensure_tool git git
ensure_tool yq yq-go

# --- 1. The repo ------------------------------------------------------------

# the checkout this runs from; empty under `curl | bash`
src=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "$(dirname "${BASH_SOURCE[0]}")/flake.nix" ]]; then
  src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [[ -z "$src" && -z "$REPO_URL" ]]; then
  REPO_URL="$(ask "Repo to install from (https URL of your nixtape repo): ")"
  REPO_URL="${REPO_URL// /}"
  [[ -n "$REPO_URL" ]] || die "No repo given"
fi
if [[ -n "$REPO_URL" ]]; then
  [[ "$REPO_URL" =~ ^(https?://|ssh://|git@|file://) ]] \
    || die "'$REPO_URL' does not look like a git URL (expected https://...)"
fi
repo_name="$(basename "${REPO_URL:-$src}" .git)"

# where the questions, the scan and the evaluation work. From the installer that's a clone in
# /tmp, copied onto the new disk once it's ready; on an installed system it's the checkout in
# ~/Projects/.config, where it stays.
if $installer; then
  work="/tmp/nixtape-install/$repo_name"
  if [[ -n "$REPO_URL" ]]; then
    rm -rf "$work"
    mkdir -p "$(dirname "$work")"
    info "Cloning $REPO_URL"
    retry "Cloning $REPO_URL" git clone --quiet "$REPO_URL" "$work"
  else
    # a checkout on the stick (cloned by hand): a copy, so this run's edits stay out of it
    [[ -d "$src/.git" ]] || die "$src is not a git checkout; clone the repo with git, or give --repo URL."
    rm -rf "$work"
    mkdir -p "$(dirname "$work")"
    cp -a "$src" "$work"
  fi
else
  work="$HOME/Projects/.config/$repo_name"
  if [[ "$src" == "$work" ]]; then
    info "Running from $work"
  elif [[ -e "$work" ]]; then
    [[ -f "$work/flake.nix" ]] || die "$work exists but is not this repo; move it out of the way first."
    warn "$work already exists, using it as is"
  elif $dry_run; then
    # nothing goes into ~ on a dry run; the checkout or a temporary clone is looked at instead
    if [[ -n "$src" ]]; then
      work="$src"
    else
      work="$(mktemp -d)/$repo_name"
      retry "Cloning $REPO_URL" git clone --quiet "$REPO_URL" "$work"
    fi
  else
    mkdir -p "$(dirname "$work")" || die "Cannot create $(dirname "$work")."
    if [[ -n "$src" ]]; then
      info "Copying $src to $work"
      cp -a "$src" "$work" || die "Copying $src to $work failed."
    else
      info "Cloning $REPO_URL to $work"
      git clone "$REPO_URL" "$work" \
        || { rm -rf "$work"; die "Cloning $REPO_URL failed (wrong URL, or no network?)."; }
    fi
  fi
fi

cd "$work" || die "Cannot enter $work"
[[ -f flake.nix ]] || die "No flake.nix in $work; this is not the nixtape repo."

# --- 2. Host, theme, user ---------------------------------------------------

hosts=()
while IFS= read -r h; do
  [[ -f "hosts/$h/default.nix" ]] && hosts+=("$h")
done < <(find hosts -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)
(( ${#hosts[@]} )) || die "No hosts found in $work/hosts (each needs a default.nix)."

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
target="$host-$theme"

[[ -f vars/vars.toml ]] || die "vars/vars.toml is missing from the repo (docs/vars.md)."
user="$(yq -p toml -o json -r '.username // ""' vars/vars.toml)" || die "vars/vars.toml is not valid TOML."
[[ -n "$user" ]] || die "vars/vars.toml has no username."
$installer || [[ "$user_name" == "$user" ]] || warn "You are '$user_name', but the config sets up the user '$user'."

# the host's files are snapshotted before they are edited; a failed or dry run puts them back
snapshot="$(mktemp -d)"
cp -a "$host_dir/." "$snapshot/"
restore_host() {
  local rc=$?
  if [[ -n "$snapshot" && -d "$snapshot" ]]; then
    if (( rc != 0 )) || $dry_run; then
      rm -rf "${work:?}/$host_dir"
      cp -a "$snapshot/." "$work/$host_dir/"
      (( rc != 0 )) && warn "Put $host_dir back the way it was before this run."
    fi
    rm -rf "$snapshot"
  fi
}
trap restore_host EXIT

echo
sed -i '/^\s*unfree\.enable\s*=/d' "$host_dir/default.nix"
if confirm "Allow the unfree software in the repo (claude-code, MS Office fonts, Steam)? [Y/n]" y; then
  info "Unfree software allowed"
else
  insert_after_hostname "$host_dir/default.nix" "unfree.enable = false;"
  info "Unfree software left out"
fi

# --- 3. The disk (installer) or the partition names (installed system) -------

reuse=false
if $installer; then
  # an earlier run that stopped after preparing the disk left it mounted
  if findmnt "$target_root" > /dev/null; then
    mounted="$(findmnt -nvo SOURCE "$target_root")"
    echo
    warn "$mounted is mounted at $target_root, likely by an earlier run of this script."
    if confirm "Install onto it as it is, without erasing it? [Y/n]" y; then
      reuse=true
      findmnt "$target_root/boot" > /dev/null || die "$target_root is mounted but $target_root/boot isn't; unmount both (sudo umount -R $target_root) and run this again."
      disk="/dev/$(lsblk -ndo PKNAME "$(findmnt -nvo SOURCE "$target_root/boot")")"
      if [[ "$mounted" == /dev/mapper/* ]]; then encrypted=1; else encrypted=0; fi
      fstype="$(findmnt -nvo FSTYPE "$target_root")"
    else
      confirm "Unmount it and choose a disk again? [Y/n]" y || die "Nothing changed; $target_root is still mounted."
      act sudo umount -R "$target_root"
      act sudo cryptsetup close cryptroot 2> /dev/null || true
    fi
  fi

  if ! $reuse; then
    # every disk but the stick this runs from
    medium="$(findmnt -nvo SOURCE /iso 2> /dev/null || true)"
    medium_disk=""
    [[ -n "$medium" ]] && medium_disk="/dev/$(lsblk -ndo PKNAME "$medium" 2> /dev/null || true)"
    disks=()
    while read -r dev size model; do
      [[ "$dev" == "$medium_disk" ]] && continue
      disks+=("$dev  $size  ${model:-?}")
    done < <(lsblk -dpno NAME,SIZE,MODEL,TYPE | awk '$NF == "disk" { $NF = ""; print }')
    (( ${#disks[@]} )) || die "No disk to install onto (only the stick this runs from)."

    echo
    info "Which disk does the system go on?"
    disk="$(choose "Disk: " "${disks[@]}")"
    disk="${disk%% *}"
    [[ -b "$disk" ]] || die "$disk is not a disk."
    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS "$disk"
    size_gb=$(( $(lsblk -bndo SIZE "$disk") / 1000000000 ))
    (( size_gb >= 64 )) || warn "$disk is ${size_gb} GB; a desktop host needs about 64 GB."

    # another disk with these names would make /dev/disk/by-partlabel ambiguous at boot
    others="$(lsblk -nrpo NAME,PKNAME,PARTLABEL | awk -v d="$disk" '$2 != d && $3 ~ /^nixtape-/ { print $1 " (" $3 ")" }')"
    [[ -z "$others" ]] || die "Other disks have nixtape partitions: $others. Rename or wipe them first (sudo sfdisk --part-label), or install onto that disk."

    # a disk an earlier run partitioned, after the stick was rebooted: use it again
    labels="$(lsblk -nrpo PKNAME,PARTLABEL | awk -v d="$disk" '$1 == d { print $2 }')"
    if grep -qx nixtape-boot <<< "$labels" && grep -qx 'nixtape-\(crypt\|root\)' <<< "$labels" \
      && confirm "$disk already has nixtape partitions. Install over them without erasing the disk? [y/N]" n; then
      reuse=true
      if grep -qx nixtape-crypt <<< "$labels"; then encrypted=1; else encrypted=0; fi
    else
      echo
      if confirm "Encrypt the disk (LUKS, a passphrase at every boot)? [Y/n]" y; then
        encrypted=1
      else
        encrypted=0
      fi
      fstype=ext4
    fi
  fi
  if (( encrypted )); then root_label=nixtape-crypt; else root_label=nixtape-root; fi
else
  echo
  info "Naming the boot partitions (only their GPT names change, no data is touched)"
  if $dry_run; then
    layout="$(sudo bash scripts/disk-labels --check)" || warn "Some boot partitions have no nixtape name yet; the real run names them."
  else
    layout="$(sudo bash scripts/disk-labels)" \
      || die "Could not name the boot partitions (see above); set fileSystems in $host_dir/default.nix by hand for this layout."
  fi
  encrypted="$(sed -n 's/^encrypted=//p' <<< "$layout")"
  fstype="$(sed -n 's/^fstype=//p' <<< "$layout")"
  [[ -n "$encrypted" && -n "$fstype" ]] || die "disk-labels gave no layout (got: $layout)"
fi

# --- 4. Hardware, and the host's settings for it ----------------------------

# no UUIDs: nixos-facter's report picks the drivers, the partitions go by their GPT names
echo
info "Scanning this machine's hardware (nixos-facter)"
bash scripts/hardware-report "$host" || die "The hardware scan failed (see above)."
# flakes see only what git tracks; a dry run leaves the index alone (a new host's scan is skipped)
$dry_run || git add "$host_dir/facter.json"

sed -i '/^\s*\(encryption\.\(enable\|device\)\|disks\.rootFsType\)\s*=/d' "$host_dir/default.nix"
if (( encrypted )); then
  info "LUKS root, with the themed unlock prompt"
else
  insert_after_hostname "$host_dir/default.nix" "encryption.enable = false;"
  info "No LUKS: the encryption module is off"
fi
# a reused disk keeps its filesystem; otherwise ext4, or what the installed system has
if [[ -n "${fstype:-}" && "$fstype" != ext4 ]]; then
  insert_after_hostname "$host_dir/default.nix" "disks.rootFsType = \"$fstype\";"
  info "Root filesystem: $fstype"
fi

# --- 5. Evaluate it all before anything changes -------------------------------

echo
info "Evaluating $target (a wrong host, theme or setting shows up here, before the disk is touched)"
# the whole system's derivation, plus what the install needs from it
# shellcheck disable=SC2016 # a nix expression, not shell
facts="$(nix eval --json "$work#nixosConfigurations.$target" --apply "s: let c = s.config; in {
  drv = c.system.build.toplevel.drvPath;
  home = c.users.users.\"$user\".home;
  substituters = (c.nix.settings.substituters or [ ]) ++ (c.nix.settings.extra-substituters or [ ]);
  keys = (c.nix.settings.trusted-public-keys or [ ]) ++ (c.nix.settings.extra-trusted-public-keys or [ ]);
  secrets = map (p: \"\${p}: \${c.rebuild.secrets.\${p}.description}\") (builtins.attrNames (c.rebuild.secrets or { }));
}")" || die "$target does not evaluate (the error is above). Nothing was changed; fix it and run this again."
user_home="$(yq -p json -o json -r '.home' <<< "$facts")"
[[ "$user_home" == /* ]] || die "$target gives $user no home directory (got '$user_home')."
mapfile -t secrets < <(yq -p json -o json -r '.secrets[]' <<< "$facts")
# the host's own binary caches (chonktop's CachyOS kernel), so the install doesn't compile them
subs="$(yq -p json -o json -r '.substituters | join(" ")' <<< "$facts")"
keys="$(yq -p json -o json -r '.keys | join(" ")' <<< "$facts")"
NIX_CONFIG+=$'\n'"extra-substituters = $subs"$'\n'"extra-trusted-public-keys = $keys"
info "$target evaluates"

# --- 6. Last check ----------------------------------------------------------

echo
info "About to install:"
printf '   host     %s, theme %s\n' "$host" "$theme"
printf '   user     %s (%s)\n' "$user" "$user_home"
if $installer; then
  if $reuse; then
    printf '   disk     %s, its nixtape partitions used again (nothing erased)\n' "$disk"
  else
    printf '   disk     %s: ERASED, then 1 GiB EFI and the rest %s\n' "$disk" "$( (( encrypted )) && echo 'LUKS + ext4' || echo ext4)"
  fi
  printf '   repo     %s\n' "$target_root$user_home/Projects/.config/$repo_name"
else
  printf '   onto     this system, for the next boot (the running one stays as it is)\n'
  printf '   repo     %s\n' "$work"
fi

if $dry_run; then
  echo
  info "Dry run: stopping here. The host's files are put back; no disk or system was changed."
  exit 0
fi

echo
if $installer && ! $reuse; then
  [[ "$(ask "Type $disk to erase it and install: ")" == "$disk" ]] || die "Not erased; nothing was changed."
else
  confirm "Install $target? [Y/n]" y || die "Not installed; nothing was changed."
fi

# --- 7. Install -------------------------------------------------------------

built=false
if $installer; then
  boot_part=/dev/disk/by-partlabel/nixtape-boot
  root_part="/dev/disk/by-partlabel/$root_label"

  if ! $reuse; then
    info "Partitioning $disk: a 1 GiB EFI partition, the rest for /"
    # nothing of the disk may stay in use: old mounts, swap, an open LUKS container
    while read -r mp; do
      [[ -n "$mp" ]] && sudo umount -R "$mp" 2> /dev/null || true
    done < <(lsblk -nrpo MOUNTPOINTS "$disk" | sort -r)
    sudo swapoff -a || true
    sudo cryptsetup close cryptroot 2> /dev/null || true
    sudo wipefs -af "$disk" > /dev/null
    sudo sgdisk --zap-all "$disk" > /dev/null
    sudo sgdisk -n1:0:+1G -t1:ef00 -c1:nixtape-boot -n2:0:0 -t2:8300 -c2:"$root_label" "$disk" > /dev/null \
      || die "Partitioning $disk failed (see above)."
    sudo partprobe "$disk" || true
    wait_for "$boot_part" "$root_part" || die "The new partitions did not show up; reboot the stick and run this again."

    sudo mkfs.fat -F 32 -n BOOT "$boot_part" > /dev/null || die "Formatting the EFI partition failed."
    if (( encrypted )); then
      info "Pick the disk passphrase (asked twice)"
      # shellcheck disable=SC2024 # the terminal is read as you, which is the point
      until sudo cryptsetup luksFormat --type luks2 --batch-mode --verify-passphrase "$root_part" < /dev/tty; do
        warn "That didn't work; try again."
      done
    fi
  fi

  if ! findmnt "$target_root" > /dev/null; then
    root_dev="$root_part"
    if (( encrypted )); then
      if [[ ! -e /dev/mapper/cryptroot ]]; then
        info "Unlocking the disk (its passphrase)"
        # shellcheck disable=SC2024 # the terminal is read as you, which is the point
        until sudo cryptsetup open "$root_part" cryptroot < /dev/tty; do
          warn "Wrong passphrase; try again."
        done
      fi
      root_dev=/dev/mapper/cryptroot
    fi
    if ! $reuse; then
      sudo mkfs.ext4 -q -F -L nixos "$root_dev" || die "Formatting / failed."
    fi
    sudo mount "$root_dev" "$target_root" || die "Mounting / at $target_root failed."
  fi
  if ! findmnt "$target_root/boot" > /dev/null; then
    sudo mkdir -p "$target_root/boot"
    sudo mount -o fmask=0077,dmask=0077 "$boot_part" "$target_root/boot" || die "Mounting the EFI partition failed."
  fi
  info "$disk is mounted at $target_root"

  # the repo goes where it lives on the new system, history and this run's edits included
  repo_dir="$target_root$user_home/Projects/.config/$repo_name"
  sudo mkdir -p "$(dirname "$repo_dir")"
  sudo rm -rf "$repo_dir"
  sudo cp -a "$work" "$repo_dir" || die "Copying the repo to $repo_dir failed."
  sudo mkdir -p "$target_root/etc"
  sudo ln -sfn "${repo_dir#"$target_root"}" "$target_root/etc/nixos" || die "Could not link $target_root/etc/nixos."
  # root builds from it while it's owned by another uid; git refuses that unless told
  sudo env HOME=/root git config --global --add safe.directory '*'

  info "Installing $target (nixos-install; the first time takes a while)"
  retry "nixos-install" sudo env HOME=/root NIX_CONFIG="$NIX_CONFIG" nixos-install --root "$target_root" \
    --no-root-passwd --no-channel-copy --flake "$repo_dir#$target"

  # the account came with the install: the home and the repo become its, and it gets a password
  uid="$(sudo nixos-enter --root "$target_root" -c "id -u $user" | tail -n1)"
  gid="$(sudo nixos-enter --root "$target_root" -c "id -g $user" | tail -n1)"
  [[ "$uid" =~ ^[0-9]+$ && "$gid" =~ ^[0-9]+$ ]] || die "The new system has no user $user."
  sudo chown -R "$uid:$gid" "$target_root$user_home"
  sudo chmod 700 "$target_root$user_home"
  if sudo nixos-enter --root "$target_root" -c "passwd -S $user" 2> /dev/null | awk '{ exit !($2 == "P") }'; then
    info "$user already has a password; keeping it"
  else
    info "Pick the password for $user"
    # shellcheck disable=SC2024 # the terminal is read as you, which is the point
    until sudo nixos-enter --root "$target_root" -c "passwd $user" < /dev/tty; do
      warn "That didn't work; try again."
    done
  fi
  info "Installed $target onto $disk"
  built=true
else
  # /etc/nixos is the checkout, as rebuild expects
  if [[ "$(readlink /etc/nixos || true)" == "$work" ]]; then
    info "/etc/nixos already links to $work"
  else
    if [[ -L /etc/nixos ]]; then
      sudo rm /etc/nixos || die "Could not remove the old /etc/nixos link."
    elif [[ -e /etc/nixos ]]; then
      backup="/etc/nixos.bak-$(date +%Y%m%d-%H%M%S)"
      sudo mv /etc/nixos "$backup" || die "Could not move the old /etc/nixos to $backup."
      info "Moved the old /etc/nixos to $backup"
    fi
    sudo ln -s "$work" /etc/nixos || die "Could not link /etc/nixos -> $work."
    info "Linked /etc/nixos -> $work"
  fi

  info "Building $target"
  build() {
    system="$(sudo_nix build --no-link --print-out-paths \
      "$work#nixosConfigurations.$target.config.system.build.toplevel")"
  }
  retry "Building $target" build
  [[ -n "$system" && -x "$system/bin/switch-to-configuration" ]] \
    || die "The build did not give a system to install (got: '$system')."
  sudo env NIX_CONFIG="$NIX_CONFIG" nix-env -p /nix/var/nix/profiles/system --set "$system" \
    || die "Could not set the system profile to $system."
  sudo "$system/bin/switch-to-configuration" boot \
    || die "Installing $system for boot failed (error above). Run this script again to retry."
  info "Installed $system for the next boot"
  built=true
fi

# the edits are final from here on: a later failure must not undo them
snapshot=""

# --- 8. Next steps ----------------------------------------------------------

echo
info "After the reboot, log in as $user and run \`rebuild\`: it sets up the GPG and SSH keys and the secrets."
if (( ${#secrets[@]} )); then
  warn "$host needs these secrets; rebuild asks for them, and their services fail until then:"
  printf '     %s\n' "${secrets[@]}"
fi

repo_now="$work"
$installer && repo_now="$repo_dir"
if [[ -n "$(sudo git -C "$repo_now" status --porcelain)" ]]; then
  echo
  info "The repo has changes from this install (the hardware scan, the host's settings); commit them after the reboot:"
  sudo git -C "$repo_now" status --short
fi

if $installer; then
  sudo mkdir -p "$target_root/var/log"
  sudo cp "$log" "$target_root/var/log/nixtape-install.log" || true
  info "This run's log is in /var/log/nixtape-install.log on the new system."
fi

if $built; then
  echo
  $installer && info "Take the stick out when the screen goes dark."
  if confirm "Reboot now? [Y/n]" y; then
    if $installer; then
      sync
      sudo umount -R "$target_root" || true
      sudo cryptsetup close cryptroot 2> /dev/null || true
    fi
    sudo reboot
  else
    info "Reboot when you're ready to start $target."
  fi
fi
