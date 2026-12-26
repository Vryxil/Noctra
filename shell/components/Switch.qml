import QtQuick
import qs.design
import qs.services

Item {
    id: s
    property bool checked: false
    signal toggled(bool on)
    implicitWidth: Math.round(50 * Theme.k); implicitHeight: Math.round(30 * Theme.k)
    opacity: enabled ? 1 : 0.35
    activeFocusOnTab: true
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: s.checked ? Theme.accent : tap.containsMouse || s.activeFocus ? Theme.alpha(Theme.ink, 0.20) : Theme.alpha(Theme.ink, 0.13)
        Behavior on color { ColorAnimation { duration: Motion.base } }
        Rectangle {
            readonly property real inset: 4 * Theme.k
            height: parent.height - 2 * inset
            width: tap.pressed ? height * 1.22 : height
            radius: height / 2; y: inset
            x: s.checked ? parent.width - width - inset : inset
            color: s.checked ? Theme.accentInk : Theme.ink
            Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
            Behavior on width { NumberAnimation { duration: Motion.quick } }
        }
    }
    function flip() { Sounds.play("interfaz"); toggled(!checked) }
    Tap { id: tap; anchors.fill: parent; onClicked: s.flip() }
    Keys.onSpacePressed: flip()
}
