#!/usr/bin/env bash
# Instala o actualiza NOCTRA desde GitHub:
#   curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash
# Las opciones de install.sh van detrás de «-s --»:
#   curl -fsSL …/get.sh | bash -s -- --dry-run
set -euo pipefail

say() {
    local l; l=${NOCTRA_LANG:-$(sed -n 's/^ *"language": *"\(es\|en\)".*/\1/p' "${XDG_CONFIG_HOME:-$HOME/.config}/noctra/config.json" 2>/dev/null | head -n1 || true)}
    case ${l:-${LC_ALL:-${LC_MESSAGES:-${LANG:-es}}}} in es*|ca*|gl*|eu*|ast*|C|C.*|POSIX*) echo "$1" ;; *) echo "$2" ;; esac
}

main() {
    local repo=${NOCTRA_REPO:-https://github.com/Vryxil/Noctra} ref=${NOCTRA_REF:-main} tmp
    command -v pacman >/dev/null || { say "NOCTRA se instala en Arch Linux: no encuentro pacman." "NOCTRA installs on Arch Linux: pacman was not found." >&2; exit 1; }
    [ "$(id -u)" -ne 0 ] || { say "Ejecútalo con tu usuario, sin sudo: pedirá permisos cuando hagan falta." "Run it as your user, without sudo: it will ask for permissions when needed." >&2; exit 1; }
    command -v python3 >/dev/null || { say "Falta Python: sudo pacman -S python" "Python is missing: sudo pacman -S python" >&2; exit 1; }
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/noctra.XXXXXXXX")
    # shellcheck disable=SC2064
    trap "rm -rf -- '$tmp'" EXIT
    say "Descargando NOCTRA ($ref)" "Downloading NOCTRA ($ref)"
    curl -fsSL --retry 3 "$repo/archive/$ref.tar.gz" | tar -xz -C "$tmp" --strip-components=1
    [ -f "$tmp/install.sh" ] || { say "La descarga no contiene NOCTRA; no se ha cambiado nada." "The download does not contain NOCTRA; nothing was changed." >&2; exit 1; }
    # La entrada estándar es este guion: las preguntas se leen del terminal.
    if { : </dev/tty; } 2>/dev/null; then bash "$tmp/install.sh" "$@" </dev/tty
    else bash "$tmp/install.sh" "$@"; fi
}
main "$@"
