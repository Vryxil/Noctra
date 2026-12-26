#!/usr/bin/env bash
# Instala NOCTRA. ./install.sh --dry-run enseña todo sin tocar nada.
set -eu
cd "$(dirname "$(readlink -f "$0")")"
command -v pacman >/dev/null || { echo "NOCTRA se instala en Arch Linux: no encuentro pacman." >&2; exit 1; }
command -v python3 >/dev/null || { echo "Falta Python: sudo pacman -S python" >&2; exit 1; }
exec python3 -B installer/noctra_setup.py install "$@"
