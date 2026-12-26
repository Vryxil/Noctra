import QtQuick
import Quickshell
import qs.core
import qs.design

// Frosted sheet. It finds its own place on screen from the fragment position,
// so moving, scrolling or tilting it costs nothing on the CPU.
Item {
    id: pane
    property real radius: Theme.r
    property color tint: Theme.surface
    property real density: Config.ui.density
    property real glow: 0.10
    property color glowColor: Theme.accent
    property real rim: 0.20
    property real shade: 0.42
    property real depth: 34 * Theme.k     // shadow reach
    property bool glass: Theme.glass
    property point windowOrigin: Qt.point(0, 0)
    readonly property var win: QsWindow.window
    default property alias content: body.data

    ShaderEffect {
        readonly property real pad: pane.shade > 0 ? pane.depth : 1
        x: -pad; y: -pad; width: pane.width + 2 * pad; height: pane.height + 2 * pad
        property real radius: pane.radius
        property real density: pane.glass && Theme.backdrop != "" ? pane.density : 1
        property real glass: pane.glass && back.status === Image.Ready ? 1 : 0
        property real glow: pane.glow
        property real rim: pane.rim
        property real shade: pane.shade
        property real dpr: pane.win?.devicePixelRatio ?? 1
        property real flip: GraphicsInfo.api === GraphicsInfo.OpenGL ? 1 : 0
        property vector2d size: Qt.vector2d(width, height)
        property vector2d origin: Qt.vector2d(pane.windowOrigin.x, pane.windowOrigin.y)
        property vector2d win: Qt.vector2d(pane.win?.width ?? 1, pane.win?.height ?? 1)
        property vector2d stage: Qt.vector2d(pane.win?.screen?.width ?? 1920, pane.win?.screen?.height ?? 1080)
        property vector2d light: Qt.vector2d(Theme.light.x * stage.x, Theme.light.y * stage.y)
        property color tint: pane.tint
        property color glowColor: pane.glowColor
        property var backdrop: back
        fragmentShader: "../shaders/pane.frag.qsb"
    }
    Image { id: back; source: Theme.backdrop; visible: false; asynchronous: false; cache: true; smooth: true }
    Item { id: body; anchors.fill: parent }
}
