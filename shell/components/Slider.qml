import QtQuick
import qs.design

// Thin until you reach for it.
Item {
    id: s
    property real value: 0
    property real max: 1
    property real step: 0.02
    property color color: Theme.ink
    property bool quiet: false
    readonly property bool hot: tap.containsMouse || tap.pressed || activeFocus
    readonly property real frac: Math.max(0, Math.min(1, (tap.pressed ? tap.held : value) / max))
    signal moved(real v)
    signal released(real v)
    implicitHeight: Math.round(30 * Theme.k); implicitWidth: 240 * Theme.k
    opacity: enabled ? 1 : 0.35
    activeFocusOnTab: true
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.round((s.hot ? 12 : 6) * Theme.k); radius: height / 2
        color: Theme.alpha(Theme.ink, 0.12)
        Behavior on height { NumberAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        Rectangle {
            height: parent.height; radius: height / 2
            width: Math.max(height, parent.width * s.frac)
            visible: s.frac > 0.001
            color: s.quiet ? Theme.inkMute : s.color
            Behavior on width { enabled: !tap.pressed; NumberAnimation { duration: Motion.quick } }
        }
    }
    MouseArea {
        id: tap
        property real held: 0
        anchors.fill: parent; hoverEnabled: true; preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function at(x) { return Math.max(0, Math.min(1, x / width)) * s.max }
        onPressed: e => { held = at(e.x); s.moved(held) }
        onPositionChanged: e => { if (pressed) { held = at(e.x); s.moved(held) } }
        onReleased: s.released(held)
        onWheel: w => { const v = Math.max(0, Math.min(s.max, s.value + (w.angleDelta.y > 0 ? 1 : -1) * s.step * s.max)); s.moved(v); s.released(v) }
    }
    function nudge(d) { const v = Math.max(0, Math.min(max, value + d * step * max)); moved(v); released(v) }
    Keys.onLeftPressed: nudge(-1)
    Keys.onRightPressed: nudge(1)
}
