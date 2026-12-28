import QtQuick
import Quickshell
import qs.design

// A body in half-light. `angle` 0 is dawn at the left, 90 noon, 180 dusk.
Item {
    id: o
    property real angle: 60
    property real front: 0.35             // how much the light comes from the viewer's side
    property real unrest: 0.3
    property real halo: 1
    property real speed: 1
    property bool live: false
    property real t: 11
    property color lit: Theme.dark ? Theme.mix(Theme.accent, Theme.third, 0.18) : Theme.mix(Theme.accent, Theme.abyss, 0.62)
    property color deep: Theme.dark ? Theme.mix(Theme.accentDeep, Theme.abyss, 0.45) : Theme.mix(Theme.accent, Theme.abyss, 0.3)
    property color air: Theme.accentSoft
    // Calm, a frame differs from the last by a hundredth of a shade, and drawing it
    // costs the whole screen: sixteen a second look the same as all of them.
    readonly property bool awake: live && visible && !Motion.still && Theme.deep
    readonly property bool calm: unrest * speed < 0.1
    FrameAnimation { running: o.awake && !o.calm; onTriggered: o.t += Math.min(frameTime, 0.05) * o.speed }
    Timer { running: o.awake && o.calm; interval: 60; repeat: true; onTriggered: o.t += 0.06 * o.speed }
    ShaderEffect {
        anchors.centerIn: parent
        width: o.width * 1.42; height: width
        property real t: o.t
        property real unrest: o.unrest
        property real halo: o.halo
        property real dpr: QsWindow.window?.devicePixelRatio ?? 1
        property real side: width
        property vector4d dir: Qt.vector4d(-Math.cos(o.angle * Math.PI / 180), Math.sin(o.angle * Math.PI / 180), o.front, 0)
        property color lit: o.lit
        property color deep: o.deep
        property color air: o.air
        fragmentShader: "../shaders/orb.frag.qsb"
    }
}
