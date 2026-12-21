#!/usr/bin/env bash
# sudo tank-subvols [--apply]: makes tank's snapshotted dirs btrfs subvolumes, which btrbk needs.
# tmpfiles "v" only makes a subvolume where nothing exists yet, so a dir copied in beforehand
# stays a plain dir and btrbk-tank fails with "Not a Btrfs subvolume".
# Each plain dir is copied into a new subvolume with reflinks (no extra space, but it still walks
# every file: minutes for a big library), swapped in, and kept as <dir>.pre-subvol-<date> until you
# delete it. Then the pods mounting it restart, so they see the new one. Without --apply it only
# says what it would do. Ctrl-C is safe: the original stays put, and a rerun picks up from there.
# args: TANK NAME... (filled in by storage.nix)
set -euo pipefail

apply=0
if [ "${1:-}" = "--apply" ]; then
  apply=1
  shift
fi
tank="$1"
shift

[ "$(id -u)" = 0 ] || { echo "run it as root: sudo tank-subvols" >&2; exit 1; }
mountpoint -q "$tank" || { echo "$tank is not mounted" >&2; exit 1; }
[ "$(stat -f -c %T "$tank")" = btrfs ] || { echo "$tank is not btrfs" >&2; exit 1; }

# the root of a subvolume is always inode 256
is_subvol() { [ "$(stat -c %i "$1")" = 256 ]; }

stamp="$(date +%Y%m%d-%H%M%S)"
todo=0
trap 'echo; echo "interrupted: the dir being copied is untouched; run it again to pick up from there" >&2; exit 130' INT TERM

for name in "$@"; do
  dir="$tank/$name"
  new="$tank/.$name.subvol-new"
  old="$tank/$name.pre-subvol-$stamp"

  # an earlier run stopped between its two renames: the copy was complete, finish the swap
  if [ ! -e "$dir" ] && [ -d "$new" ]; then
    echo "$name: finishing the swap an earlier run stopped in"
    todo=1
    [ "$apply" = 1 ] || continue
    mv -T "$new" "$dir"
    continue
  fi

  if [ ! -e "$dir" ]; then
    echo "$name: missing, creating it as a subvolume"
    todo=1
    [ "$apply" = 1 ] || continue
    btrfs -q subvolume create "$dir"
  elif is_subvol "$dir"; then
    echo "$name: already a subvolume"
  elif [ -d "$dir" ]; then
    echo "$name: plain dir, converting (the old one stays as $name.pre-subvol-$stamp)"
    todo=1
    [ "$apply" = 1 ] || continue
    # an earlier run stopped mid-copy; the original is whole, so the partial copy goes
    if [ -e "$new" ]; then
      echo "  removing the partial copy an earlier run left in $new"
      btrfs -q subvolume delete "$new"
    fi
    echo "  copying $(du -sh --apparent-size "$dir" | cut -f1) ($(find "$dir" -xdev | wc -l) entries); big dirs take minutes"
    start=$SECONDS
    btrfs -q subvolume create "$new"
    # contents with owners, modes, times, ACLs and xattrs; the dir itself takes the old one's too
    cp -a --reflink=always "$dir/." "$new/"
    chown --reference="$dir" "$new"
    chmod --reference="$dir" "$new"
    touch --reference="$dir" "$new"
    mv -T "$dir" "$old"
    mv -T "$new" "$dir"
    echo "  done in $((SECONDS - start))s"
  else
    echo "$name: $dir is not a directory, skipping" >&2
  fi
done

# converted now or by an earlier run, old copy not deleted yet
converted=()
olds=()
for name in "$@"; do
  for o in "$tank/$name".pre-subvol-*; do
    [ -d "$o" ] || continue
    converted+=("$tank/$name")
    olds+=("$o")
  done
done
[ "${#olds[@]}" = 0 ] || todo=1

if [ "$todo" = 0 ]; then
  echo "nothing to do"
  exit 0
fi
if [ "$apply" = 0 ]; then
  echo
  [ "${#olds[@]}" = 0 ] || echo "old copies still there: ${olds[*]}"
  echo "nothing changed; run: sudo tank-subvols --apply"
  exit 0
fi

# pods keep the old dir bind-mounted until they restart
if [ "${#converted[@]}" -gt 0 ] && command -v k3s >/dev/null; then
  prefixes="$(printf '%s\n' "${converted[@]}" | sort -u | jq -R . | jq -s .)"
  k3s kubectl get deployments,statefulsets -A -o json \
    | jq -r --argjson p "$prefixes" '
        .items[]
        | select([.spec.template.spec.volumes[]?.hostPath.path // empty
                  | . as $v | $p[] | select($v == . or ($v | startswith(. + "/")))] | length > 0)
        | "\(.metadata.namespace) \(.kind | ascii_downcase)/\(.metadata.name)"' \
    | sort -u \
    | while read -r ns obj; do
        echo "restarting $ns $obj"
        k3s kubectl -n "$ns" rollout restart "$obj"
      done
fi

echo
echo "done. Once the apps look right, free the old copies:"
for o in "${olds[@]}"; do
  echo "  sudo rm -rf '$o'"
done
echo "then: sudo systemctl start btrbk-tank"
