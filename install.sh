#!/usr/bin/env bash
# Instala NOCTRA. ./install.sh --dry-run enseña todo sin tocar nada.
set -eu
cd "$(dirname "$(readlink -f "$0")")"
say() { case ${NOCTRA_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-es}}}} in es*|ca*|gl*|eu*|ast*|C|C.*|POSIX*) echo "$1" ;; *) echo "$2" ;; esac; }
command -v pacman >/dev/null || { say "NOCTRA se instala en Arch Linux: no encuentro pacman." "NOCTRA installs on Arch Linux: pacman was not found." >&2; exit 1; }
command -v python3 >/dev/null || { say "Falta Python: sudo pacman -S python" "Python is missing: sudo pacman -S python" >&2; exit 1; }
exec python3 -B installer/noctra_setup.py install "$@"
