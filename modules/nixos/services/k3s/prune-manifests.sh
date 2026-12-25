#!/usr/bin/env bash
# prune-manifests.sh KEEP: NixOS links manifests into k3s's folder but never removes
# them. Each store link not in KEEP (a file name per line) loses its k3s AddOn, taking
# the app's objects along, then the link. Namespaces stay (delete by hand); k3s's own
# files aren't links, so they stay.
set -euo pipefail
keep="$1"
dir="${K3S_DIR:-/var/lib/rancher/k3s}/server/manifests"

if [ ! -s "$keep" ]
then
    echo "empty keep list: pruning nothing" >&2
    exit 1
fi

stale=()
for f in "$dir"/*.yaml
do
    [ -L "$f" ] || continue
    case "$(readlink "$f")" in
        /nix/store/*) ;;
        *) continue ;;
    esac
    name="$(basename "$f")"
    grep -qxF "$name" "$keep" || stale+=("$name")
done
[ "${#stale[@]}" -gt 0 ] || exit 0

# AddOn first: without the link, a failed delete would never retry
for _ in $(seq 60)
do
    k3s kubectl get --raw /readyz >/dev/null 2>&1 && break
    sleep 5
done
for name in "${stale[@]}"
do
    addon="${name%.yaml}"
    k3s kubectl delete addon -n kube-system "$addon" --ignore-not-found
    rm "$dir/$name"
    echo "pruned $addon (its namespace stays)"
done
