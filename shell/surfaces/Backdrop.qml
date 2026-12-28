import QtQuick
import Quickshell
import Quickshell.Hyprland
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
    visible: !Live.covers(modelData.name)      // an animated one is playing: nothing to paint underneath

    // Shows nothing. The first capture has to agree on formats with the compositor;
    // done here, at the start, whoever asks to share the screen does not wait for it.
    ScreencopyView {}

    // Not before the preferences are read: the stock picture would come first, and then the change.
    readonly property string wanted: Config.ready ? Walls.pathFor(modelData.name) : ""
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
    // --- depth between workspaces -------------------------------------------------
    // The windows travel the whole screen; the picture behind them only a little,
    // towards the side where that workspace lives.
    readonly property bool roams: Shell.onHyprland && Theme.deep && !Motion.still && fit === "cubrir"
    readonly property int here: Shell.onHyprland ? Hyprland.monitors.values.find(m => m.name === modelData.name)?.activeWorkspace?.id ?? 1 : 1
    readonly property int last: Shell.onHyprland ? Math.max(5, ...Hyprland.workspaces.values.map(s => s.id)) : 5
    property real place: 0                // -1 first workspace .. 1 last
    onHereChanged: _settle()
    onLastChanged: _settle()
    function _settle() { if (here > 0) place = (here - 1) / (last - 1) * 2 - 1 }
    Behavior on place { NumberAnimation { duration: Motion.k * 640; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }

    Item {
        id: land
        readonly property real spare: w.roams ? 0.035 : 0
        width: w.width; height: w.height
        transform: [ Scale { origin.x: w.width / 2; origin.y: w.height / 2; xScale: 1 + 2 * land.spare; yScale: xScale }, Translate { x: -w.place * land.spare * w.width } ]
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
            NumberAnimation { id: run; target: fx; property: "t"; from: 0; to: 1; duration: Motion.k * (fx.mode === 0 ? 2600 : fx.mode === 1 ? 1900 : 1500); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.30, 0.0, 0.20, 1.0, 1, 1]
                onFinished: { w.rear.path = "" } }
        }
    }
    onWantedChanged: load()
    Component.onCompleted: { _settle(); load() }
    function load() {
        if (!wanted || wanted === shown) return
        if (!shown) { shown = wanted; front.path = wanted; return }
        shown = wanted
        rear.path = wanted
        swap.restart()
    }
    Timer { id: swap; interval: 0; onTriggered: w._maybe() }
    Connections { target: Shell; function onActiveChanged() { if (Shell.active === "") { swap.interval = Motion.quick; swap.restart() } } }
    Connections { target: a; function onReadyChanged() { w._maybe() } }
    Connections { target: b; function onReadyChanged() { w._maybe() } }
    function _maybe() {
        if (rear.path !== shown || !rear.ready) return
        if (Shell.active !== "" && !Motion.still) return      // it is worth seeing: wait for the desktop
        flip = !flip
        if (Motion.still) { rear.path = ""; return }
        const m = Config.wallpaper.transition
        fx.mode = m === "profundidad" ? 1 : m === "disolver" ? 2 : m === "azar" ? Math.floor(Math.random() * 3) : 0
        sa.scheduleUpdate(); sb.scheduleUpdate()
        run.restart()
    }
}
