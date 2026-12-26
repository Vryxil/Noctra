pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Shared shell state: which module is open, where, and with what intent.
Singleton {
    id: root
    property string active: ""            // module on stage, "" when the desktop is clear
    property string previous: ""
    property string settingsPage: "pantallas"
    property var intent: ({})             // e.g. { page: "audio" } for the settings module
    signal pick(string kind)              // "images" or "folder", handled on the desktop
    property ShellScreen screen: Quickshell.screens[0] ?? null
    property bool locked: false
    property bool secure: false
    property bool shown: false            // the stage is lit; layers key their entrance on this
    property point pointer: Qt.point(0, 0) // eased, -1..1 from the centre; drives parallax

    readonly property bool onHyprland: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? true : false
    readonly property var modules: ({
        dashboard:     { title: "Ahora",          glyph: "home" },
        notifications: { title: "Avisos",         glyph: "bell" },
        player:        { title: "Música",         glyph: "music" },
        clipboard:     { title: "Portapapeles",   glyph: "clipboard" },
        wallpapers:    { title: "Fondos",         glyph: "image" },
        performance:   { title: "Rendimiento",    glyph: "activity" },
        power:         { title: "Energía",        glyph: "bolt" },
        settings:      { title: "Ajustes",        glyph: "sliders" }
    })

    // Where the user is looking, live; notices and levels follow it.
    readonly property ShellScreen focus_: (onHyprland ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) : null) ?? Quickshell.screens[0] ?? null

    function focusedScreen() {
        const m = onHyprland ? Hyprland.focusedMonitor : null
        if (m) for (const s of Quickshell.screens) if (s.name === m.name) return s
        return screen && Quickshell.screens.includes(screen) ? screen : Quickshell.screens[0]
    }
    function open(name, params) {
        if (locked || !modules[name]) return
        screen = focusedScreen()
        intent = params || {}
        previous = active
        active = name
    }
    function close() { previous = active; active = "" }
    function toggle(name, params) { active === name ? close() : open(name, params) }
    function lock() { active = ""; locked = true }

    // Sends a Lua expression to Hyprland (0.55+ speaks Lua only).
    // Programs get back the Qt theme the shell gave up for itself (see bin/noctra).
    readonly property string qtTheme: Quickshell.env("NOCTRA_QT_THEME") || ""
    function run(command, dir) { Quickshell.execDetached({ command: command, workingDirectory: dir || Paths.home, environment: qtTheme ? { QT_QPA_PLATFORMTHEME: qtTheme } : {} }) }
    function launch(entry) { run(entry.runInTerminal ? ["kitty", ...entry.command] : entry.command, entry.workingDirectory) }
    function hypr(lua) { if (onHyprland) Quickshell.execDetached(["hyprctl", "eval", lua]) }
}
