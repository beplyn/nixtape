#!/usr/bin/env bash
# Compiles the shaders next to this script into .qsb files in $1 (haku's cache;
# WallSwitch runs this at startup). Only what changed is rebuilt. The repo keeps
# no binaries, so the .qsb files are never committed.
set -euo pipefail
src=$(dirname "$(readlink -f "$0")")
out=${1:?usage: build.sh <output dir>}
mkdir -p "$out"
qsb=""
for f in "$src"/*.frag "$src"/*.vert; do
    [ -e "$f" ] || continue
    dest="$out/$(basename "$f").qsb"
    [ "$dest" -nt "$f" ] && continue
    [ -n "$qsb" ] || qsb=$(command -v qsb || echo "$(nix build --no-link --print-out-paths nixpkgs#qt6.qtshadertools)/bin/qsb")
    "$qsb" --qt6 -o "$dest" "$f"
done
