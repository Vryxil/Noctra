pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design

// NOCTRA's pointer: the engine draws it with every palette, this puts it on.
// Whichever was there before is remembered, and comes back when this is off.
Singleton {
    id: root
    readonly property string name: "Noctra-Pointer"
    readonly property var c: Config.pointer
    property string _drawn: ""            // mark of the files on disk
    property string _worn: ""
    property bool _busy: false
    property bool _again: false

    // Drawn after the palette is in place, never in its way.
    function draw() {
        if (!Config.ready || !Shell.onHyprland) return
        const t = Theme.palette.tokens
        if (!c.on || !t || !Engine.online) { wear(); return }
        if (_busy) { _again = true; return }
        _busy = true; _again = false
        const next = () => { root._busy = false; if (root._again) root.draw() }
        Engine.call("pointer.write", { tokens: t }, mark => { root._drawn = mark; root.wear(); next() }, e => { console.warn("puntero:", e); next() })
    }
    function wear() {
        Hypr.fit()
        if (!c.on) { if (c.before.theme) { _put(c.before.theme, c.before.size, false); Config.pointer.before = ({}) } _worn = ""; return }
        const mark = _drawn
        if (!mark || _worn === mark + c.size) return
        if (!c.before.theme) { if (!was.running) was.running = true; return }
        _worn = mark + c.size
        _put(name, c.size, true)
    }
    // Hyprland skips a theme it believes it already has, new drawing or not:
    // it is handed another in between, a single shape, and reads the files again.
    // Both in one request, so no frame is ever drawn with the other.
    // Giving the old one back, what was never set is left unset.
    function _put(theme, size, again) {
        Shell.hypr("hl.env('XCURSOR_THEME', " + Hypr.lua(theme) + "); hl.env('XCURSOR_SIZE', '" + size + "')")       // for what opens from now on
        Quickshell.execDetached(["sh", "-c", (again ? 'hyprctl --batch "setcursor $1/swap $2 ; setcursor $1 $2"; ' : 'hyprctl setcursor "$1" "$2"; ') + 'k=org.gnome.desktop.interface; ' + (again ? "" : 'gsettings reset $k cursor-theme; gsettings reset $k cursor-size; ')
            + '[ "$(gsettings get $k cursor-theme)" = "\'$1\'" ] || gsettings set $k cursor-theme "$1"; [ "$(gsettings get $k cursor-size)" = "$2" ] || gsettings set $k cursor-size "$2"', "sh", theme, String(size)])
    }
    Process {
        id: was
        command: ["sh", "-c", 'k=org.gnome.desktop.interface; echo "${XCURSOR_THEME:-$(gsettings get $k cursor-theme 2>/dev/null)}"; echo "${XCURSOR_SIZE:-$(gsettings get $k cursor-size 2>/dev/null)}"']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").map(x => x.replace(/'/g, "").trim())
                Config.pointer.before = { theme: l[0] && l[0] !== root.name ? l[0] : "default", size: parseInt(l[1]) || 24 }
                root.wear()
            }
        }
    }
    Connections { target: Theme; function onPaletteChanged() { Qt.callLater(root.draw) } }
    Connections { target: Config; function onLoaded() { Qt.callLater(root.draw) } }
    Connections { target: Engine; function onOnlineChanged() { if (!Engine.online) root._busy = false; else Qt.callLater(root.draw) } }
    Connections { target: Config.pointer; function onOnChanged() { Qt.callLater(root.draw) } function onSizeChanged() { Qt.callLater(root.wear) } }
}
