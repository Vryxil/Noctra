import QtQuick
import qs.design

// A large level: the whole surface is the control, and it says what it is.
Item {
    id: l
    property string label
    property string glyph
    property string reading: Math.round(value * 100) + ""
    property real value: 0
    property real max: 1
    property bool off: false
    property bool solid: false             // floating over windows instead of the stage
    property point windowOrigin: Qt.point(0, 0)
    signal moved(real v)
    signal glyphClicked()
    implicitHeight: Math.round(64 * Theme.k)
    readonly property bool slim: height < 56 * Theme.k      // the answer to a key, not a control
    readonly property real frac: enabled ? Math.max(0, Math.min(1, (area.pressed ? area.held : value) / max)) : 0
    readonly property real edge: width * frac
    Pane {
        anchors.fill: parent; radius: height / 2; density: l.solid ? 0.9 : 0.5; shade: l.solid ? 0.5 : 0.3; tint: l.solid ? Theme.raised : Theme.surface; windowOrigin: l.windowOrigin
        Item {
            id: fill
            height: parent.height; clip: true
            width: l.frac <= 0.001 ? 0 : Math.max(height, l.edge)
            Behavior on width { enabled: !area.pressed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
            Rectangle {
                width: l.frac <= 0.001 ? 0 : fill.width; height: parent.height; radius: height / 2
                color: l.off ? Theme.alpha(Theme.ink, 0.14) : area.containsMouse ? Theme.accentSoft : Theme.accent
                Behavior on color { ColorAnimation { duration: Motion.base } }
            }
        }
        component Face: Item {
            property color fg
            width: l.width; height: l.height
            Glyph { id: gl; name: l.glyph; color: parent.fg; x: l.height * 0.36; anchors.verticalCenter: parent.verticalCenter; size: Math.round((l.slim ? 19 : 24) * Theme.k) }
            Txt { text: l.label; color: parent.fg; weight: 560; size: l.slim ? Type.body : Type.lead; anchors { left: gl.right; leftMargin: (l.slim ? 10 : 14) * Theme.k; verticalCenter: parent.verticalCenter; right: num.left; rightMargin: 8 } }
            Txt { id: num; text: l.reading; color: parent.fg; weight: 560; size: l.slim ? Type.body : Type.lead; anchors { right: parent.right; rightMargin: l.height * 0.4; verticalCenter: parent.verticalCenter } }
        }
        Face { fg: l.enabled ? Theme.ink : Theme.inkMute }
        // The same words again in dark ink, revealed only over the lit part.
        Item { width: fill.width; height: parent.height; clip: true; visible: !l.off; Face { fg: Theme.accentInk } }
    }
    MouseArea {
        id: area
        property real held: 0
        property bool dragged: false
        anchors.fill: parent; hoverEnabled: true; preventStealing: true; enabled: l.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: e => { dragged = e.x > height * 1.05; if (dragged) { held = Math.max(0, Math.min(1, e.x / width)) * l.max; l.moved(held) } else held = l.value }
        onPositionChanged: e => { if (pressed && (dragged || Math.abs(e.x - height * 0.5) > height * 0.6)) { dragged = true; held = Math.max(0, Math.min(1, e.x / width)) * l.max; l.moved(held) } }
        onReleased: if (!dragged) l.glyphClicked()
        onWheel: w => l.moved(Math.max(0, Math.min(l.max, l.value + (w.angleDelta.y > 0 ? 0.03 : -0.03))))
    }
}
