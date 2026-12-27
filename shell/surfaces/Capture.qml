import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.design
import qs.services
import qs.components

// Choosing what to keep. The screen stands still, everything outside the choice
// steps back, and what is taken lifts off towards the notices.
PanelWindow {
    id: w
    required property var modelData
    readonly property real k: Theme.k
    readonly property bool on: Shots.open && still.status === Image.Ready
    readonly property bool main: Shots.home === modelData.name
    readonly property string mode: Shots.mode
    screen: modelData
    visible: on || veil.r > 0.004 || ghost.busy
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-captura"
    WlrLayershell.keyboardFocus: on && main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    mask: Region { width: w.on ? w.width : 0; height: w.on ? w.height : 0 }

    Image {
        id: still
        anchors.fill: parent; asynchronous: true
        visible: w.on
        source: Shots.frames[w.modelData.name] ? Paths.url(Shots.frames[w.modelData.name]) : ""
    }

    // --- the choice ---------------------------------------------------------------
    property point from: Qt.point(0, 0)
    property bool pulling: false
    property var under: null                         // window below the pointer
    readonly property rect sel: {
        if (mode === "ventana") return under ? Shots.local(under, w.modelData) : Qt.rect(0, 0, 0, 0)
        if (mode === "pantalla") return hand.containsMouse ? Qt.rect(0, 0, width, height) : Qt.rect(0, 0, 0, 0)
        if (!pulling) return Qt.rect(0, 0, 0, 0)
        const x = Math.min(from.x, hand.px), y = Math.min(from.y, hand.py)
        return Qt.rect(x, y, Math.max(from.x, hand.px) - x, Math.max(from.y, hand.py) - y)
    }
    readonly property bool chosen: sel.width > 0 && sel.height > 0
    readonly property real ratio: still.sourceSize.width / Math.max(1, width)
    onModeChanged: { pulling = false; look() }
    onOnChanged: { pulling = false; under = null; if (on) { look(); if (main) keys.forceActiveFocus() } }
    function look() {
        if (mode !== "ventana" || !hand.containsMouse) { under = null; return }
        const x = hand.px + modelData.x, y = hand.py + modelData.y
        under = Shots.windows.find(v => v.screen === modelData.name && x >= v.x && y >= v.y && x < v.x + v.w && y < v.y + v.h) ?? null
    }
    function take() {
        if (mode === "ventana") { if (under) Shots.shootWindow(under) }
        else if (chosen) Shots.shoot(modelData.name, sel, 0)
    }

    // Four sheets of shade around it. Windows are followed; a hand-drawn edge is not.
    Item {
        id: veil
        property real r: w.on ? 1 : 0
        Behavior on r { NumberAnimation { duration: w.on ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        anchors.fill: parent; opacity: r
        readonly property color tone: Theme.alpha(Theme.abyss, w.chosen ? 0.62 : 0.40)
        property rect hole: w.chosen ? w.sel : w.mode === "sector" ? Qt.rect(hand.px, hand.py, 0, 0) : Qt.rect(width / 2, height / 2, 0, 0)
        Behavior on hole { enabled: w.on && w.mode !== "sector"; PropertyAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        Rectangle { width: parent.width; height: veil.hole.y; color: veil.tone }
        Rectangle { y: veil.hole.y + veil.hole.height; width: parent.width; height: parent.height - y; color: veil.tone }
        Rectangle { y: veil.hole.y; width: veil.hole.x; height: veil.hole.height; color: veil.tone }
        Rectangle { x: veil.hole.x + veil.hole.width; y: veil.hole.y; width: parent.width - x; height: veil.hole.height; color: veil.tone }
        Rectangle {
            visible: w.chosen
            readonly property real out: w.mode === "sector" ? 1 : w.mode === "ventana" ? 2 * w.k : -10 * w.k
            x: veil.hole.x - out; y: veil.hole.y - out; width: veil.hole.width + 2 * out; height: veil.hole.height + 2 * out
            radius: w.mode === "sector" ? 0 : w.mode === "ventana" ? (w.under?.radius ?? 0) + out : Theme.r
            color: "transparent"; border.width: w.mode === "sector" ? 1 : 2 * w.k; border.color: Theme.alpha(Theme.ink, w.mode === "sector" ? 0.85 : 0.7)
        }
    }

    MouseArea {
        id: hand
        // Whole logical pixels: half a pixel cannot be kept.
        readonly property real px: Math.max(0, Math.min(w.width, Math.round(mouseX)))
        readonly property real py: Math.max(0, Math.min(w.height, Math.round(mouseY)))
        anchors.fill: parent; enabled: w.on; hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: w.mode === "sector" ? Qt.CrossCursor : Qt.PointingHandCursor
        onPositionChanged: w.look()
        onContainsMouseChanged: w.look()
        onPressed: m => { if (m.button === Qt.RightButton) { w.pulling ? w.pulling = false : Shots.cancel(); return } if (w.mode === "sector") { w.from = Qt.point(px, py); w.pulling = true } }
        onReleased: m => {
            if (m.button !== Qt.LeftButton) return
            if (w.mode !== "sector") { w.look(); w.take(); return }
            if (w.pulling && w.sel.width >= 4 && w.sel.height >= 4) w.take()      // less than that was a slip
            w.pulling = false
        }
    }
    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            e.accepted = true
            if (e.key === Qt.Key_Escape) { w.pulling ? w.pulling = false : Shots.cancel() }
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) Shots.turn(1)
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) Shots.turn(-1)
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_3) Shots.setMode(Shots.modes[e.key - Qt.Key_1]?.id)
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.take()
        }
    }

    // --- what it measures, and a closer look at the edge --------------------------------
    Item {
        id: lens
        readonly property bool up: w.on && w.mode === "sector" && hand.containsMouse && !bar.hot
        readonly property real side: 120 * w.k
        readonly property int span: 15                                     // logical pixels across
        readonly property real gap: 26 * w.k
        visible: up; width: side; height: side
        x: hand.px + gap + side > w.width - 8 ? hand.px - gap - side : hand.px + gap
        y: hand.py + gap + side + 44 * w.k > w.height ? hand.py - gap - side - 44 * w.k : hand.py + gap
        ClippingRectangle {
            anchors.fill: parent; radius: Theme.rSmall; color: Theme.abyss
            border.width: 1; border.color: Theme.alpha(Theme.ink, 0.28)
            ShaderEffectSource {
                anchors.fill: parent; sourceItem: lens.up ? still : null; smooth: false; live: true
                sourceRect: Qt.rect(hand.px - Math.floor(lens.span / 2), hand.py - Math.floor(lens.span / 2), lens.span, lens.span)
                textureSize: Qt.size(Math.round(lens.span * w.ratio), Math.round(lens.span * w.ratio))
            }
            Rectangle { anchors.centerIn: parent; width: lens.side / lens.span; height: width; color: "transparent"; border.width: 1; border.color: Theme.ink }
        }
        Rectangle {
            visible: w.pulling; y: parent.height + 8 * w.k; width: parent.width; height: 34 * w.k; radius: height / 2; color: Theme.alpha(Theme.abyss, 0.86)
            Txt { anchors.centerIn: parent; text: Math.round(w.sel.width * w.ratio) + " × " + Math.round(w.sel.height * w.ratio); size: Type.caption; weight: 600; font.features: ({ tnum: 1 }) }
        }
    }

    Pane {
        id: bar
        readonly property bool up: w.on && w.main && !w.pulling
        readonly property bool hot: over.hovered && up
        property real r: up ? 1 : 0
        Behavior on r { NumberAnimation { duration: bar.up ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        visible: r > 0.01; opacity: r
        radius: height / 2; tint: Theme.raised; density: 0.9; shade: 0.5
        width: deck.implicitWidth + 24 * w.k; height: 68 * w.k
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 48 * w.k + (1 - r) * 24 * w.k
        HoverHandler { id: over }
        MouseArea { anchors.fill: parent; hoverEnabled: true }                     // the desk below is not to be shot through the bar
        Row {
            id: deck
            anchors.centerIn: parent; spacing: 18 * w.k
            Tabs { visible: !Shots.lent; anchors.verticalCenter: parent.verticalCenter; options: Shots.modes; value: Shots.mode; onPicked: id => { Shots.setMode(id); keys.forceActiveFocus() } }
            Txt {
                anchors.verticalCenter: parent.verticalCenter; tone: 1; width: 250 * w.k; elide: Text.ElideRight
                text: Shots.lent ? Lang.t("Arrastra para elegir qué se verá") : w.mode === "sector" ? Lang.t("Arrastra para elegir") : w.mode === "pantalla" ? Lang.t("Pulsa en la pantalla que quieras") : !Shots.windows.length ? Lang.t("No hay ventanas a la vista") : w.under ? w.under.name : Lang.t("Pulsa en una ventana")
            }
            Button { anchors.verticalCenter: parent.verticalCenter; glyph: "close"; kind: "plain"; size: 44 * w.k; onClicked: Shots.cancel() }
        }
    }

    // --- the moment it is taken -------------------------------------------------------
    Connections {
        target: Shots
        function onTaken(name, area, radius) { if (name === w.modelData.name) ghost.go(area, radius) }
    }
    ClippingRectangle {
        id: ghost
        property bool busy: false
        property rect area: Qt.rect(0, 0, 0, 0)
        property string src: ""
        property real r: 0
        function go(a, rad) { lift.stop(); area = a; radius = rad; src = Paths.url(Shots.frames[w.modelData.name]); r = 0; busy = true; if (shotPic.status === Image.Ready) lift.start() }
        visible: busy && shotPic.status === Image.Ready
        x: area.x; y: area.y; width: area.width; height: area.height
        color: "transparent"
        opacity: r < 0.25 ? 1 : 1 - (r - 0.25) / 0.75
        scale: 1 - 0.06 * r
        transform: Translate { y: -18 * w.k * ghost.r }
        Image { id: shotPic; x: -ghost.area.x; y: -ghost.area.y; width: w.width; height: w.height; asynchronous: true; source: ghost.src; onStatusChanged: if (ghost.busy) { if (status === Image.Ready) lift.start(); else if (status === Image.Error) ghost.busy = false } }
        Rectangle { anchors.fill: parent; color: Theme.mix(Theme.accentSoft, Theme.ink, 0.5); opacity: 0.16 * Math.max(0, 1 - ghost.r * 1.8) }
        NumberAnimation {
            id: lift; target: ghost; property: "r"; from: 0; to: 1; duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle
            onFinished: { ghost.busy = false; ghost.src = ""; if (!Shots.open) Shots.frames = {} }
        }
    }
}
