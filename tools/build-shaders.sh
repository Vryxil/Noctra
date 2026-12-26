#!/usr/bin/env bash
# Compiles every shell shader to Qt's portable .qsb format.
# usage: tools/build-shaders.sh [SRC_DIR] [OUT_DIR]
set -euo pipefail
src=${1:-$(cd "$(dirname "$0")/../shell/shaders" && pwd)} out=${2:-$src}
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
mkdir -p "$out"
for f in "$src"/*.frag; do "$qsb" --glsl "300 es,310 es,330" --batchable -o "$out/$(basename "$f").qsb" "$f"; done
