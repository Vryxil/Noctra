#!/usr/bin/env bash
# Builds the engine and runs the shell from this checkout, reloading on save.
# Nothing is installed; preferences are the ones of your user.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd) root=${NOCTRA_BUILD:-$here/build}/root
mkdir -p "$root/bin"
cmake -S "$here/engine" -B "$root/../engine" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$root/../engine" -j"$(nproc)"
for l in shell:shell sounds:assets/sounds wallpapers:assets/wallpapers templates:engine/templates; do ln -sfn "$here/${l#*:}" "$root/${l%%:*}"; done
ln -sf ../../engine/noctrad "$root/bin/noctrad"
export NOCTRA_ROOT=$root NOCTRA_ENGINE=$root/bin/noctrad NOCTRA_DEV=1
exec "$here/bin/noctra" run
