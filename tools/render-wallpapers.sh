#!/usr/bin/env bash
# Renders the original NOCTRA wallpapers from their GLSL sources.
# usage: tools/render-wallpapers.sh OUTDIR [WIDTH] [HEIGHT] [AA] [name...]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$1 w=${2:-3840} h=${3:-2160} aa=${4:-2}; shift $(( $# < 4 ? $# : 4 ))
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
names=("$@"); [ ${#names[@]} -gt 0 ] || names=($(cd "$here/wallpapers" && ls *.frag | sed 's/\.frag$//'))
for n in "${names[@]}"; do
  cat "$here/wallpapers/common.glsl" "$here/wallpapers/$n.frag" > "$tmp/$n.frag"
  "$qsb" --glsl "310 es,330" -o "$tmp/$n.qsb" "$tmp/$n.frag"
  cat > "$tmp/$n.qml" <<QML
import QtQuick
import QtQuick.Window
Window { visible: true; width: 64; height: 64; color: "black"
  ShaderEffect { id: fx; width: $w; height: $h; property vector2d res: Qt.vector2d($w, $h); property real aa: $aa; fragmentShader: "$n.qsb" }
  Timer { interval: 50; running: true; onTriggered: fx.grabToImage(r => { r.saveToFile("$out/$n.png"); Qt.quit() }, Qt.size($w, $h)) } }
QML
  /usr/lib/qt6/bin/qml "$tmp/$n.qml"
  echo "$n"
done
