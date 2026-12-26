#!/usr/bin/env bash
# Instala o actualiza NOCTRA desde GitHub:
#   curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash
# Las opciones de install.sh van detrás de «-s --»:
#   curl -fsSL …/get.sh | bash -s -- --dry-run
set -euo pipefail

main() {
    local repo=${NOCTRA_REPO:-https://github.com/Vryxil/Noctra} ref=${NOCTRA_REF:-main} tmp
    command -v pacman >/dev/null || { echo "NOCTRA se instala en Arch Linux: no encuentro pacman." >&2; exit 1; }
    [ "$(id -u)" -ne 0 ] || { echo "Ejecútalo con tu usuario, sin sudo: pedirá permisos cuando hagan falta." >&2; exit 1; }
    command -v python3 >/dev/null || { echo "Falta Python: sudo pacman -S python" >&2; exit 1; }
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/noctra.XXXXXXXX")
    # shellcheck disable=SC2064
    trap "rm -rf -- '$tmp'" EXIT
    echo "Descargando NOCTRA ($ref)"
    curl -fsSL --retry 3 "$repo/archive/$ref.tar.gz" | tar -xz -C "$tmp" --strip-components=1
    [ -f "$tmp/install.sh" ] || { echo "La descarga no contiene NOCTRA; no se ha cambiado nada." >&2; exit 1; }
    # La entrada estándar es este guion: las preguntas se leen del terminal.
    if { : </dev/tty; } 2>/dev/null; then bash "$tmp/install.sh" "$@" </dev/tty
    else bash "$tmp/install.sh" "$@"; fi
}
main "$@"
