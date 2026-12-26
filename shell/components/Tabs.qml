import QtQuick
import qs.design
import qs.services

// Words, not boxes: the chosen one is lit by a pill that travels.
Item {
    id: t
    property var options: []              // [{ id, text }] or strings
    property var value
    property int fontSize: Type.body
    property real size: Theme.control
    property bool boxed: true
    signal picked(var id)
    implicitHeight: size
    implicitWidth: row.implicitWidth + (boxed ? 8 * Theme.k : 0)
    readonly property int index: options.findIndex(o => (o.id ?? o) === value)
    Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.wash; visible: t.boxed }
    Rectangle {
        readonly property var it: rep.count > 0 && t.index >= 0 ? rep.itemAt(t.index) : null
        visible: it !== null
        x: row.x + (it?.x ?? 0); width: it?.width ?? 0
        y: row.y; height: row.height; radius: height / 2
        color: t.boxed ? Theme.alpha(Theme.ink, 0.13) : Theme.ink
        Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        Behavior on width { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        height: t.size - (t.boxed ? 8 * Theme.k : 0)
        Repeater {
            id: rep
            model: t.options
            Item {
                required property var modelData
                required property int index
                readonly property bool on: index === t.index
                width: tx.implicitWidth + t.size * 0.72; height: row.height
                Txt { id: tx; anchors.centerIn: parent; text: parent.modelData.text ?? parent.modelData; size: t.fontSize; weight: 520
                    color: parent.on ? (t.boxed ? Theme.ink : Theme.abyss) : hov.containsMouse ? Theme.ink : Theme.inkMute
                    Behavior on color { ColorAnimation { duration: Motion.quick } } }
                Tap { id: hov; anchors.fill: parent; onClicked: { Sounds.play("interfaz"); t.picked(parent.modelData.id ?? parent.modelData) } }
            }
        }
    }
}
