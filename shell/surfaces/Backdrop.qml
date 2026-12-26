import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services

// The wallpaper. Two pictures only exist while one is becoming the other.
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "noctra-fondo"
    color: Theme.abyss

    readonly property string wanted: Walls.pathFor(modelData.name)
    readonly property string fit: Walls.fitFor(modelData.name)
    readonly property point offset: Walls.offsetFor(modelData.name)
    property bool flip: false
    property string shown: ""
    readonly property Item front: flip ? b : a
    readonly property Item rear: flip ? a : b

    component Picture: Item {
        id: pic
        property string path
        readonly property bool ready: img.status === Image.Ready
        readonly property bool failed: img.status === Image.Error
        anchors.fill: parent
        clip: true
        Image {
            id: img
            readonly property bool cover: w.fit === "cubrir"
            readonly property real ar: implicitHeight > 0 ? implicitWidth / implicitHeight : 1.78
            readonly property bool wide: ar > w.width / Math.max(1, w.height)
            width: cover ? (wide ? w.height * ar : w.width) : w.width
            height: cover ? (wide ? w.height : w.width / ar) : w.height
            x: (w.width - width) * w.offset.x; y: (w.height - height) * w.offset.y
            source: Paths.url(pic.path)
            asynchronous: true; cache: false; autoTransform: true; mipmap: w.fit !== "cubrir"
            fillMode: w.fit === "ajustar" ? Image.PreserveAspectFit : w.fit === "centrar" ? Image.Pad : w.fit === "mosaico" ? Image.Tile : Image.Stretch
            // Decode at the size it will be seen, not at the file's size.
            sourceSize: w.fit === "cubrir" || w.fit === "ajustar" ? Qt.size(0, Math.ceil(w.height * (w.devicePixelRatio || 1) * 1.12)) : undefined
        }
    }
    Picture { id: a; z: w.flip ? 0 : 1 }
    Picture { id: b; z: w.flip ? 1 : 0 }
    ShaderEffectSource { id: sa; sourceItem: w.rear; live: false; hideSource: false; visible: false; width: 1; height: 1 }
    ShaderEffectSource { id: sb; sourceItem: w.front; live: false; hideSource: false; visible: false; width: 1; height: 1 }
    ShaderEffect {
        id: fx
        z: 2
        anchors.fill: parent
        visible: run.running
        property real t: 0
        property real aspect: width / height
        property int mode: 0
        property vector2d centre: Qt.vector2d(Walls.focus.x, Walls.focus.y)
        property var from: sa
        property var to: sb
        fragmentShader: "../shaders/wall.frag.qsb"
        NumberAnimation { id: run; target: fx; property: "t"; from: 0; to: 1; duration: fx.mode === 2 ? Motion.k * 700 : Motion.k * 1300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.30, 0.0, 0.20, 1.0, 1, 1]
            onFinished: { w.rear.path = "" } }
    }
    onWantedChanged: load()
    Component.onCompleted: load()
    function load() {
        if (!wanted || wanted === shown) return
        if (!shown) { shown = wanted; front.path = wanted; return }
        shown = wanted
        rear.path = wanted
        swap.restart()
    }
    Timer { id: swap; interval: 0; onTriggered: w._maybe() }
    Connections { target: a; function onReadyChanged() { w._maybe() } }
    Connections { target: b; function onReadyChanged() { w._maybe() } }
    function _maybe() {
        if (rear.path !== shown || !rear.ready) return
        flip = !flip
        if (Motion.still) { rear.path = ""; return }
        const m = Config.wallpaper.transition
        fx.mode = m === "profundidad" ? 1 : m === "disolver" ? 2 : m === "azar" ? Math.floor(Math.random() * 3) : 0
        sa.scheduleUpdate(); sb.scheduleUpdate()
        run.restart()
    }
}
