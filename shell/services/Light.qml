pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Panel and external-monitor brightness, plus the night filter.
Singleton {
    id: root
    property var displays: []
    property string ddc: Lang.t("sin comprobar")
    readonly property bool available: displays.some(d => feature(d, "brillo"))
    readonly property var main: displays.find(d => d.kind === "backlight") ?? displays.find(d => feature(d, "brillo")) ?? null
    readonly property real value: main ? feature(main, "brillo")?.ratio ?? 0 : 0
    property bool nightReady: false       // hyprsunset installed
    signal touched(var display)

    function feature(d, key) { return d?.features?.find(f => f.key === key) ?? null }
    function detect() { Engine.call("light.detect", { ddc: Config.light.ddc }) }
    function set(display, key, v, ok) {
        const f = feature(display, key)
        if (f) Engine.call("light.set", { display: display.id, code: f.code, value: v }, ok, e => console.warn("brillo:", e))
    }
    // The monitor under focus wins; otherwise the main one.
    function target() {
        const s = Shell.focusedScreen()?.name
        return displays.find(d => d.connector === s && feature(d, "brillo")) ?? main
    }
    function bump(dir) {
        const d = target()
        if (!d) return
        const v = feature(d, "brillo").ratio, s = Config.light.step / 100
        // finer steps near the dark end, where the eye notices more
        set(d, "brillo", Math.max(0.01, Math.min(1, v + dir * (v + dir * 0.001 < 0.1 ? s * 0.4 : s))))
        touched(d)
    }
    Connections {
        target: Engine
        function onEvent(name, data) { if (name === "light") { root.displays = data.displays; root.ddc = data.ddc } }
        function onOnlineChanged() { if (Engine.online) root.detect() }
    }
    Connections { target: Quickshell; function onScreensChanged() { later.restart() } }
    Timer { id: later; interval: 2500; onTriggered: root.detect() }

    // Night filter: hyprsunset is started only while the filter is on.
    readonly property bool night: Config.light.night
    onNightChanged: night ? _apply() : null
    Process { running: true; command: ["sh", "-c", "command -v hyprsunset"]; onExited: c => root.nightReady = c === 0 }
    Process {
        id: sunset
        command: ["hyprsunset", "--temperature", String(Config.light.kelvin), "--gamma", String(Config.light.gamma)]
        running: root.night && root.nightReady && Shell.onHyprland
    }
    function _apply() {
        if (!sunset.running || !nightReady) return
        Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(Config.light.kelvin)])
        Quickshell.execDetached(["hyprctl", "hyprsunset", "gamma", String(Config.light.gamma)])
    }
    Connections { target: Config.light; function onKelvinChanged() { tune.restart() } function onGammaChanged() { tune.restart() } }
    Timer { id: tune; interval: 60; onTriggered: root._apply() }
}
