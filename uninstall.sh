#!/usr/bin/env bash
# Retira NOCTRA y restaura lo que había. Enseña una vista previa y pregunta.
set -eu
cd "$(dirname "$(readlink -f "$0")")"
exec python3 -B installer/noctra_setup.py uninstall "$@"
