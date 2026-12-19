#!/usr/bin/env bash
# Compiles the shaders next to this script into the .qsb files QML loads.
set -euo pipefail
cd "$(dirname "$0")"
qsb=$(command -v qsb || echo "$(nix build --no-link --print-out-paths nixpkgs#qt6.qtshadertools)/bin/qsb")
for f in *.frag *.vert; do
    [ -e "$f" ] || continue
    "$qsb" --qt6 -o "$f.qsb" "$f"
done
