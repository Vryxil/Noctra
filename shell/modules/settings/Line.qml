import QtQuick
import qs.design
import qs.components

// One setting: what it is on the left, its control on the right. `below`
// holds controls too wide for a row.
Item {
    id: l
    property string title
    property string hint
    property bool on: true
    default property alias control: right.data
    property alias below: under.data
    visible: true
    width: parent?.width ?? 0
    height: Math.max(62 * Theme.k, text.implicitHeight + 26 * Theme.k) + (under.implicitHeight > 0 ? under.implicitHeight + 14 * Theme.k : 0)
    opacity: on ? 1 : 0.45
    enabled: on
    Column {
        id: text
        x: 22 * Theme.k; y: (Math.max(62 * Theme.k, implicitHeight + 26 * Theme.k) - implicitHeight) / 2
        width: parent.width - 44 * Theme.k - right.width - (right.width > 0 ? 24 * Theme.k : 0); spacing: 3 * Theme.k
        Txt { text: l.title; width: parent.width; weight: 500 }
        Txt { visible: l.hint !== ""; text: l.hint; size: Type.caption; tone: 2; width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.2 }
    }
    Row { id: right; spacing: 10 * Theme.k; anchors { right: parent.right; rightMargin: 20 * Theme.k } y: text.y + (text.implicitHeight - height) / 2 }
    Column { id: under; x: 22 * Theme.k; width: parent.width - 44 * Theme.k; y: Math.max(62 * Theme.k, text.implicitHeight + 26 * Theme.k); spacing: 10 * Theme.k }
}
