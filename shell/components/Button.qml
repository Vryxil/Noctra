import QtQuick
import qs.design
import qs.services

// kind: solid (one per view), soft, plain, danger
Item {
    id: b
    property string text
    property string glyph
    property string kind: "soft"
    property bool active: false
    property real size: Theme.control
    property int fontSize: Type.body
    readonly property bool hot: tap.containsMouse || activeFocus
    readonly property bool lone: text === ""
    signal clicked()
    signal alternate()
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.38
    implicitHeight: size
    implicitWidth: lone ? size : row.implicitWidth + size * 0.9
    readonly property color fg: kind === "solid" ? Theme.abyss : kind === "danger" ? (hot ? Theme.abyss : Theme.crit) : active ? Theme.accentInk : Theme.ink
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: b.kind === "solid" ? (tap.pressed ? Theme.inkSoft : Theme.ink)
             : b.kind === "danger" ? (b.hot ? Theme.crit : Theme.alpha(Theme.crit, 0.14))
             : b.active ? (b.hot ? Theme.accentSoft : Theme.accent)
             : tap.pressed ? Theme.washPress : b.hot ? Theme.washHover : b.kind === "plain" ? Theme.alpha(Theme.ink, 0) : Theme.wash
        Behavior on color { ColorAnimation { duration: Motion.quick } }
    }
    scale: tap.pressed ? 0.965 : 1
    Behavior on scale { NumberAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Math.round(9 * Theme.k)
        Glyph { visible: b.glyph !== ""; name: b.glyph; color: b.fg; size: b.size * 0.46; anchors.verticalCenter: parent.verticalCenter }
        Txt { visible: !b.lone; text: b.text; size: b.fontSize; weight: 540; color: b.fg; anchors.verticalCenter: parent.verticalCenter }
    }
    Tap { id: tap; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => { if (e.button === Qt.RightButton) b.alternate(); else { Sounds.play("interfaz"); b.clicked() } } }
    Keys.onPressed: e => { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { b.clicked(); e.accepted = true } }
}
