import QtQuick
import qs.design
import qs.components
import qs.core

// A value that unfolds in place into its alternatives. No floating menus.
Item {
    id: s
    property string title
    property string hint
    property var options: []               // [{ id, text, note?, font?, icon? }]
    property var value
    property bool open: false
    property int rows: 6
    signal picked(var id)
    // Folding empties the list and takes the pressed row with it, so the choice
    // is announced from here and not from the row.
    function choose(id) { open = false; picked(id) }
    readonly property var current: options.find(o => o.id === value)
    readonly property bool choice: options.length > (current ? 1 : 0)     // a single one still has to be chosen
    width: parent?.width ?? 0
    height: head.height + (open ? list.height + 10 * Theme.k : 0)
    clip: true
    Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
    Line {
        id: head; title: s.title; hint: s.hint; on: s.options.length > 0
        AppIcon { visible: (s.current?.icon ?? "") !== ""; anchors.verticalCenter: parent.verticalCenter; name: s.current?.icon ?? ""; size: 24 * Theme.k }
        Txt { anchors.verticalCenter: parent.verticalCenter; text: s.current?.text ?? (s.value ? String(s.value) : s.choice ? Lang.t("Elegir") : "–"); tone: 1; width: Math.min(implicitWidth, 320 * Theme.k); font.family: s.current?.font ?? Type.text }
        Glyph { anchors.verticalCenter: parent.verticalCenter; name: "down"; size: 18 * Theme.k; color: Theme.inkMute; rotation: s.open ? 180 : 0; visible: s.choice; Behavior on rotation { NumberAnimation { duration: Motion.base } } }
    }
    Tap { width: parent.width; height: head.height; enabled: s.choice; onClicked: s.open = !s.open }
    ListView {
        id: list
        y: head.height; x: 12 * Theme.k; width: parent.width - 24 * Theme.k
        height: Math.min(s.rows, count) * 44 * Theme.k; clip: true; visible: s.height > head.height + 1
        model: s.open ? s.options : []; boundsBehavior: Flickable.StopAtBounds
        onModelChanged: { const i = s.options.findIndex(o => o.id === s.value); if (i > 0) positionViewAtIndex(i, ListView.Center) }
        delegate: Item {
            id: o
            required property var modelData
            readonly property bool on: modelData.id === s.value
            width: list.width; height: 44 * Theme.k
            Rectangle { anchors.fill: parent; radius: Theme.rSmall; color: o.on ? Theme.washPress : ht.containsMouse ? Theme.wash : "transparent" }
            AppIcon { visible: name !== ""; x: 12 * Theme.k; anchors.verticalCenter: parent.verticalCenter; name: o.modelData.icon ?? ""; size: 24 * Theme.k }
            Txt { x: (o.modelData.icon ? 48 : 12) * Theme.k; anchors.verticalCenter: parent.verticalCenter; text: o.modelData.text; tone: o.on ? 0 : 1; weight: o.on ? 560 : 440; font.family: o.modelData.font ?? Type.text; width: parent.width - 60 * Theme.k - note.width }
            Txt { id: note; anchors { right: parent.right; rightMargin: 44 * Theme.k; verticalCenter: parent.verticalCenter } text: o.modelData.note ?? ""; size: Type.caption; tone: 2 }
            Glyph { visible: o.on; name: "check"; size: 18 * Theme.k; color: Theme.accent; anchors { right: parent.right; rightMargin: 14 * Theme.k; verticalCenter: parent.verticalCenter } }
            Tap { id: ht; anchors.fill: parent; onClicked: s.choose(o.modelData.id) }
        }
    }
}
