import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// One line to write on, and under it what was written. Nothing asks to be
// saved: Enter keeps it, and so does leaving halfway.
Pane {
    id: n
    readonly property real k: Theme.k
    readonly property bool busy: field.input.activeFocus
    property string draft: field.text
    function write() { field.input.forceActiveFocus() }
    function keep() { Notes.add(draft); field.text = "" }
    radius: Theme.rLarge; glow: 0.12
    Component.onDestruction: Notes.add(draft)
    // Escape leaves the writing first, and then the dashboard.
    Keys.onEscapePressed: e => { if (busy) { keep(); field.input.focus = false } else e.accepted = false }

    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: n.write() }
    Field {
        id: field
        x: 16 * n.k; y: 16 * n.k; width: parent.width - 2 * x
        glyph: "plus"; placeholder: Lang.t("Apunta algo"); input.maximumLength: 500
        input.anchors.rightMargin: back.visible ? back.width + 8 * n.k : height * 0.4
        onAccepted: n.keep()
        Button { id: back; visible: Notes.gone !== null; anchors { right: parent.right; rightMargin: 4 * n.k; verticalCenter: parent.verticalCenter } size: 36 * n.k; glyph: "undo"; text: Lang.t("Deshacer"); kind: "plain"; onClicked: Notes.undo() }
    }
    Column {
        visible: opacity > 0; opacity: Notes.list.length ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.pad }
        spacing: 6 * n.k
        Txt { text: Lang.t("Notas"); size: Type.title }
        Txt { text: Lang.t("Lo que apuntes se queda aquí"); tone: 2; width: parent.width }
    }
    ListView {
        id: list
        anchors { left: field.left; right: field.right; top: field.bottom; topMargin: 8 * n.k; bottom: parent.bottom; bottomMargin: 12 * n.k }
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: Notes.list; objectProp: "id" }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.base } }
        remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Motion.quick } }
        displaced: Transition { NumberAnimation { property: "y"; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } NumberAnimation { property: "opacity"; to: 1; duration: Motion.quick } }
        delegate: Item {
            id: row
            required property var modelData
            readonly property bool hot: over.hovered || body.activeFocus
            width: list.width; height: body.implicitHeight + 14 * n.k
            Component.onDestruction: Notes.edit(modelData.id, body.text)
            HoverHandler { id: over }
            Rectangle { anchors.fill: parent; radius: Theme.rSmall; color: row.hot ? Theme.wash : Theme.alpha(Theme.ink, 0); Behavior on color { ColorAnimation { duration: Motion.quick } } }
            TextEdit {
                id: body
                x: 12 * n.k; width: parent.width - x - 40 * n.k; anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.text; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; selectByMouse: true
                color: Theme.ink; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
                font.family: Type.text; font.pixelSize: Type.body; font.weight: 460
                onActiveFocusChanged: if (!activeFocus) Notes.edit(row.modelData.id, text)
                Keys.onPressed: e => { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Escape) { focus = false; e.accepted = true } }
            }
            Button { anchors { right: parent.right; rightMargin: 3 * n.k; top: parent.top; topMargin: 2 * n.k } visible: opacity > 0; opacity: row.hot ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.quick } }
                size: 30 * n.k; glyph: "trash"; kind: "plain"; activeFocusOnTab: false; onClicked: Notes.drop(row.modelData.id) }
        }
    }
}
