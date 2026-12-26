import QtQuick
import Quickshell
import qs.design

Item {
    id: p
    property url source
    property real radius: Theme.rSmall
    property real zoom: 1
    property real dim: 0
    property real fade: 0
    property color shade: Theme.abyss
    property point centre: Qt.point(0.5, 0.5)
    property int decode: Math.ceil(width * 1.5)
    readonly property bool ready: img.status === Image.Ready
    readonly property alias status: img.status
    Rectangle { anchors.fill: parent; radius: p.radius; color: Theme.wash; visible: !p.ready }
    Image {
        id: img
        source: p.source; visible: false; asynchronous: true; cache: true; mipmap: true
        sourceSize.width: Math.max(0, p.decode)
        autoTransform: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: p.ready
        opacity: p.ready ? 1 : 0
        property var source: img
        property real radius: p.radius
        property real zoom: p.zoom
        property real dim: p.dim
        property real fade: p.fade
        property real dpr: QsWindow.window?.devicePixelRatio ?? 1
        property vector2d size: Qt.vector2d(width, height)
        property vector2d centre: Qt.vector2d(p.centre.x, p.centre.y)
        property color shade: p.shade
        fragmentShader: "../shaders/photo.frag.qsb"
    }
}
