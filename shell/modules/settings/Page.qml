import QtQuick
import qs.design

// Two columns when there is room: the settings, and something to look at.
Item {
    id: p
    default property alias groups: col.data
    property alias aside: side.data
    readonly property bool split: side.implicitHeight > 0 && width > 900 * Theme.k
    width: parent?.width ?? 0
    implicitHeight: Math.max(col.implicitHeight, split ? side.implicitHeight : col.implicitHeight + (side.implicitHeight > 0 ? side.implicitHeight + 30 * Theme.k : 0))
    Column { id: col; width: p.split ? parent.width - 380 * Theme.k : Math.min(parent.width, 860 * Theme.k); spacing: 30 * Theme.k; y: !p.split && side.implicitHeight > 0 ? side.implicitHeight + 30 * Theme.k : 0 }
    Column { id: side; width: p.split ? 340 * Theme.k : Math.min(parent.width, 860 * Theme.k); x: p.split ? parent.width - width : 0; spacing: 20 * Theme.k }
}
