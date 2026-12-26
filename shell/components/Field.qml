import QtQuick
import qs.design

Item {
    id: f
    property alias text: input.text
    property string placeholder
    property string glyph: ""
    property bool secret: false
    property alias input: input
    property int fontSize: Type.body
    signal accepted(string text)
    signal edited(string text)
    implicitHeight: Theme.control; implicitWidth: 280 * Theme.k
    Rectangle {
        anchors.fill: parent; radius: height / 2
        color: input.activeFocus ? Theme.washHover : Theme.wash
        Behavior on color { ColorAnimation { duration: Motion.quick } }
    }
    Glyph { id: gl; visible: f.glyph !== ""; name: f.glyph; color: Theme.inkMute; size: f.height * 0.44; x: f.height * 0.36; anchors.verticalCenter: parent.verticalCenter }
    TextInput {
        id: input
        anchors { left: f.glyph !== "" ? gl.right : parent.left; leftMargin: f.glyph !== "" ? 10 * Theme.k : f.height * 0.42; right: parent.right; rightMargin: f.height * 0.4; verticalCenter: parent.verticalCenter }
        color: Theme.ink; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk
        font.family: Type.text; font.pixelSize: f.fontSize; font.weight: 460
        clip: true; selectByMouse: true
        echoMode: f.secret ? TextInput.Password : TextInput.Normal
        onAccepted: f.accepted(text)
        onTextEdited: f.edited(text)
        Txt { visible: input.text === "" && !input.preeditText; text: f.placeholder; tone: 2; size: f.fontSize; anchors.fill: parent }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: e => { input.forceActiveFocus(); e.accepted = false } }
}
