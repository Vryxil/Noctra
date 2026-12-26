import QtQuick
import qs.design
import qs.components

// A titled set of rows on one sheet.
Column {
    id: g
    property string title
    property string note
    property bool bare: false
    default property alias rows: col.data
    width: parent?.width ?? 0
    spacing: 12 * Theme.k
    Txt { visible: g.title !== ""; text: g.title; size: Type.lead; weight: 580; leftPadding: 4 * Theme.k }
    Pane {
        width: parent.width; height: col.implicitHeight + 16 * Theme.k; radius: Theme.r; shade: 0.22; density: 0.56; visible: !g.bare
        Column { id: col; y: 8 * Theme.k; width: parent.width }
    }
    Txt { visible: g.note !== ""; text: g.note; size: Type.caption; tone: 2; width: parent.width - 8 * Theme.k; x: 4 * Theme.k; wrapMode: Text.WordWrap; lineHeight: 1.25 }
}
