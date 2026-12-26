pragma Singleton
import QtQuick
import Quickshell

// Where everything lives. The tree is self-contained: <root>/shell, bin,
// templates, sounds, wallpapers.
Singleton {
    readonly property string home: Quickshell.env("HOME")
    readonly property string root: Quickshell.env("NOCTRA_ROOT") || Quickshell.shellPath("..")
    readonly property string engine: Quickshell.env("NOCTRA_ENGINE") || root + "/bin/noctrad"
    readonly property string templates: root + "/templates"
    readonly property string sounds: root + "/sounds"
    readonly property string wallpapers: root + "/wallpapers"
    readonly property string config: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/noctra"
    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/noctra"
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/noctra"
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") + "/noctra"
    readonly property string hypr: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/hypr/noctra"
    readonly property string kitty: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/kitty/noctra"

    function pretty(p) { return p && p.startsWith(home) ? "~" + p.slice(home.length) : (p || "") }
    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : "" }
}
