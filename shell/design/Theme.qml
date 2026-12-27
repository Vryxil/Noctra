pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Live design tokens. The engine writes palette.json; every colour below
// drifts to its new value, so a wallpaper change washes over the shell.
Singleton {
    id: root
    property var palette: ({})
    property int fade: 0
    readonly property bool dark: (palette.mode ?? "dark") !== "light"
    readonly property url backdrop: palette.backdrop ? Paths.url(palette.backdrop) : ""
    readonly property var ansi: palette.ansi ?? []

    // Where the light comes from: the brightest region of the wallpaper, 0..1.
    property point light: Qt.point(0.72, 0.18)

    property color abyss: "#07080a"
    property color base: "#0d0f12"
    property color surface: "#15171b"
    property color raised: "#1d2025"
    property color overlay: "#292c32"
    property color line: "#2d3037"
    property color lineStrong: "#40444c"
    property color ink: "#f0f1f4"
    property color inkSoft: "#c2c5cc"
    property color inkMute: "#90949d"
    property color accent: "#b8becb"
    property color accentSoft: "#d5d9e2"
    property color accentDeep: "#353b47"
    property color accentInk: "#0f1114"
    property color second: "#b5aeb9"
    property color third: "#adbabe"
    property color ok: "#7fc79a"
    property color warn: "#e0be72"
    property color crit: "#ec7f74"

    Behavior on abyss { ColorAnimation { duration: root.fade } }
    Behavior on base { ColorAnimation { duration: root.fade } }
    Behavior on surface { ColorAnimation { duration: root.fade } }
    Behavior on raised { ColorAnimation { duration: root.fade } }
    Behavior on overlay { ColorAnimation { duration: root.fade } }
    Behavior on ink { ColorAnimation { duration: root.fade } }
    Behavior on inkSoft { ColorAnimation { duration: root.fade } }
    Behavior on inkMute { ColorAnimation { duration: root.fade } }
    Behavior on accent { ColorAnimation { duration: root.fade } }
    Behavior on accentSoft { ColorAnimation { duration: root.fade } }
    Behavior on accentDeep { ColorAnimation { duration: root.fade } }
    Behavior on second { ColorAnimation { duration: root.fade } }
    Behavior on third { ColorAnimation { duration: root.fade } }

    // Geometry. Everything scales from one factor: the user's preference times
    // a fit so the same composition holds from a small laptop to a 4K panel.
    readonly property real fit: {
        let f = 1.35
        for (const s of Quickshell.screens) f = Math.min(f, s.width / 1920, s.height / 1080)
        return Math.max(0.66, f)
    }
    readonly property real k: Config.ui.scale * fit
    readonly property int gap: Math.round(16 * k)
    readonly property int pad: Math.round(24 * k)
    readonly property int control: Math.round(44 * k)
    readonly property int rSmall: Math.round(14 * k)
    readonly property int r: Math.round(24 * k)
    readonly property int rLarge: Math.round(34 * k)
    // The top panel, here because others leave it room. Hyprland keeps the last
    // 4 px between it and the windows; floating, the rest of its margin evens them out.
    readonly property bool barFloats: Config.ui.barStyle !== "franja"
    readonly property real barOpacity: barFloats ? Config.ui.barGlass : Config.ui.barOpacity
    readonly property int barTall: Math.round(34 * k)
    readonly property int barEdge: barFloats ? Math.round(6 * k) : 0
    readonly property int barShadow: barFloats ? Math.round(24 * k) : 0
    readonly property int barRoom: barEdge + barTall + Math.max(0, barEdge - 4)
    readonly property bool glass: Config.ui.effects !== "reducido"
    readonly property bool deep: Config.ui.effects === "completo"      // parallax and 3D scenes

    // Fills that sit on a pane: a wash of ink, so they read as light, not as boxes.
    readonly property color wash: alpha(ink, dark ? 0.055 : 0.05)
    readonly property color washHover: alpha(ink, dark ? 0.10 : 0.09)
    readonly property color washPress: alpha(ink, dark ? 0.15 : 0.14)

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t) }
    // Neutral until it matters: loads only take colour when they deserve attention.
    function heat(v) { return v < 0.7 ? accent : v < 0.88 ? mix(accent, warn, (v - 0.7) / 0.18) : mix(warn, crit, Math.min(1, (v - 0.88) / 0.1)) }

    function adopt(p) {
        const t = p.tokens
        if (!t || p.stamp === palette.stamp) return
        fade = palette.tokens ? Motion.drift : 0
        palette = p
        abyss = t.void; base = t.base; surface = t.surface; raised = t.raised; overlay = t.overlay
        line = t.line; lineStrong = t.lineStrong
        ink = t.ink; inkSoft = t.inkSoft; inkMute = t.inkMute
        accent = t.accent; accentSoft = t.accentSoft; accentDeep = t.accentDeep; accentInk = t.accentInk
        second = t.second; third = t.third; ok = t.ok; warn = t.warn; crit = t.crit
        if (p.source) light = Qt.point(p.source[0], p.source[1])
    }

    FileView {
        path: Paths.state + "/palette.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.adopt(JSON.parse(text())) } catch (e) { console.warn("palette.json ilegible:", e) } }
    }
}
