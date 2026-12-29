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
    property string _worn: ""

    // Called with each palette, and when the switch or the size move.
    function wear() {
        if (!Config.ready || !Shell.onHyprland) return
        Hypr.fit()
        if (!c.on) { if (c.before.theme) { _put(c.before.theme, c.before.size, false); Config.pointer.before = ({}) } _worn = ""; return }
        const mark = Theme.palette.pointer
        if (!mark || _worn === mark + c.size) return
        if (!c.before.theme) { if (!was.running) was.running = true; return }
        _worn = mark + c.size
        _put(name, c.size, true)
    }
    // Hyprland skips a theme it believes it already has, new drawing or not:
    // asked for another size first, it reads the files again.
    function _put(theme, size, again) {
        Shell.hypr("hl.env('XCURSOR_THEME', " + Hypr.lua(theme) + "); hl.env('XCURSOR_SIZE', '" + size + "')")       // for what opens from now on
        Quickshell.execDetached(["sh", "-c", (again ? 'hyprctl setcursor "$1" $(($2 + 1)); ' : "") + 'hyprctl setcursor "$1" "$2"; k=org.gnome.desktop.interface; gsettings set $k cursor-theme "$1"; gsettings set $k cursor-size "$2"', "sh", theme, String(size)])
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
    Connections { target: Theme; function onPaletteChanged() { Qt.callLater(root.wear) } }
    Connections { target: Config; function onLoaded() { Qt.callLater(root.wear) } }
    Connections { target: Config.pointer; function onOnChanged() { Qt.callLater(root.wear) } function onSizeChanged() { Qt.callLater(root.wear) } }
}
