import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services
import qs.components

// Notices arriving over the desktop. They wait while the pointer is on them.
PanelWindow {
    id: w
    readonly property string at: Config.notifications.corner
    readonly property real gap: 14 * Theme.k
    readonly property real cw: 440 * Theme.k
    readonly property real m: 40 * Theme.k             // room for shadows
    readonly property real head: Config.ui.bar === "fija" && Config.ui.barSide === "arriba" ? Theme.barRoom : 18 * Theme.k
    screen: Shell.focus_
    visible: rep.count > 0
    anchors { top: true; left: at.endsWith("izquierda"); right: at.endsWith("derecha") }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: cw + 2 * m; implicitHeight: Math.min(screen?.height ?? 1080, col.total + 2 * m + head)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-avisos"
    WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    property bool typing: Notices.toasts.some(t => t.reply)
    color: "transparent"
    mask: Region { item: col }
    readonly property point origin: Qt.point(at.endsWith("izquierda") ? 0 : at.endsWith("derecha") ? (screen?.width ?? 0) - width : ((screen?.width ?? 0) - width) / 2, 0)
    Item {
        id: col
        x: w.m; y: w.head + 4 * Theme.k; width: w.cw; height: total
        property int rev: 0
        readonly property real total: { rev; let s = 0; for (let i = 0; i < rep.count; i++) s += (rep.itemAt(i)?.height ?? 0) + w.gap; return s }
        Repeater {
            id: rep
            model: ScriptModel { values: Notices.toasts.map(t => t.id) }
            onItemAdded: col.rev++
            onItemRemoved: col.rev++
            Item {
                id: t
                required property string modelData
                required property int index
                property var e: ({ urgency: 1 })
                Binding { target: t; property: "e"; value: Notices.toasts.find(x => x.id === t.modelData) ?? t.e; restoreMode: Binding.RestoreNone; when: Notices.toasts.some(x => x.id === t.modelData) }
                width: w.cw; height: card.implicitHeight; z: -index
                y: { col.rev; let s = 0; for (let i = 0; i < index; i++) s += (rep.itemAt(i)?.height ?? 0) + w.gap; return s }
                Behavior on y { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                property real r: 0
                Component.onCompleted: r = 1
                Behavior on r { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                opacity: Math.min(1, r * 1.4)
                transform: [Scale { origin.x: w.cw / 2; origin.y: 0; xScale: 0.92 + 0.08 * t.r; yScale: xScale }, Translate { y: (1 - t.r) * -34 * Theme.k }]
                NoticeCard { id: card; anchors.fill: parent; e: t.e; toast: true; toastOrigin: w.origin }
                readonly property real life: e.timeout > 0 ? Math.min(30000, e.timeout) : e.urgency === 2 || e.timeout === 0 ? 0 : Config.notifications.timeout * 1000 * (e.actions?.length ? 1.6 : 1)
                Timer { running: t.life > 0 && !card.hot; interval: Math.max(1500, t.life); onTriggered: { t.r = 0; end.restart() } }
                Timer { id: end; interval: Motion.base; onTriggered: Notices.lapse(t.modelData) }
            }
        }
    }
}
