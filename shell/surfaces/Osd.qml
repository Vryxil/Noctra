import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services
import qs.components

// The answer to a hardware key: one capsule, the quantity itself, gone at once.
PanelWindow {
    id: w
    property string what: ""
    property var d: ({ glyph: "", label: "", value: 0, max: 1, reading: "", off: false })
    readonly property bool up: hold.running
    screen: Shell.focus_
    visible: up || cap.r > 0.01
    anchors.bottom: true
    margins.bottom: 60 * Theme.k
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 460 * Theme.k; implicitHeight: 150 * Theme.k
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-nivel"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}
    Timer { id: hold; interval: 1300 }
    function say(o) { if (["dashboard", "settings"].includes(Shell.active) || Shell.locked) return; d = Object.assign({ max: 1, off: false, value: 0 }, o); hold.restart() }
    Connections { target: Audio
        function onVolumeTouched() { w.say({ glyph: Audio.muted ? "mute" : "speaker", label: Audio.nameOf(Audio.sink), value: Audio.volume, max: Audio.ceiling, reading: Audio.muted ? "silencio" : Math.round(Audio.volume * 100) + "", off: Audio.muted }) }
        function onMicTouched() { w.say({ glyph: Audio.micMuted ? "micOff" : "mic", label: "Micrófono", value: Audio.micVolume, reading: Audio.micMuted ? "silencio" : Math.round(Audio.micVolume * 100) + "", off: Audio.micMuted }) } }
    Connections { target: Light; function onTouched(x) { w.say({ glyph: "sun", label: x?.name || "Brillo", value: Light.value, reading: Math.round(Light.value * 100) + "" }) } }
    Connections { target: Energy; function onProfileTouched(id) { if (Shell.active !== "power") w.say({ glyph: Energy.info[id]?.glyph ?? "bolt", label: Energy.info[id]?.name ?? id, value: id === "performance" ? 1 : id === "balanced" ? 0.55 : 0.2, reading: "" }) } }
    Item {
        id: cap
        property real r: w.up ? 1 : 0
        Behavior on r { NumberAnimation { duration: w.up ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: w.up ? Motion.settle : Motion.leave } }
        width: 380 * Theme.k; height: 68 * Theme.k; anchors.centerIn: parent
        opacity: r; scale: 0.94 + 0.06 * r
        transform: Translate { y: (1 - cap.r) * 18 * Theme.k }
        Level { anchors.fill: parent; glyph: w.d.glyph; label: w.d.label; value: w.d.value; max: w.d.max; reading: w.d.reading; off: w.d.off
            solid: true; windowOrigin: Qt.point(((w.screen?.width ?? 0) - w.width) / 2, (w.screen?.height ?? 0) - w.height - 60 * Theme.k) }
    }
}
