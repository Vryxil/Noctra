import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Avisos": the left says it in a sentence; the right lets each conversation
// rest as a pile that opens when you ask.
FocusScope {
    id: p
    readonly property real presence: 0.40
    readonly property real cover: 0.96
    readonly property real k: Theme.k
    readonly property real mx: Math.max(64 * k, width * 0.075)
    property string only: ""
    readonly property var list: Notices.history
    readonly property var groups: {
        const o = {}, r = []
        for (const h of list) { if (only && h.app !== only) continue; if (!o[h.app]) { o[h.app] = { app: h.app, icon: h.icon, items: [] }; r.push(o[h.app]) } o[h.app].items.push(h) }
        return r.sort((a, b) => Math.max(...b.items.map(i => i.urgency)) - Math.max(...a.items.map(i => i.urgency)) || b.items[0].time - a.items[0].time)
    }
    readonly property var apps: { const o = {}; for (const h of list) (o[h.app] = o[h.app] ?? { app: h.app, icon: h.icon, n: 0 }).n++; return Object.values(o) }
    readonly property var num: [Lang.t("Ningún"), Lang.t("Un"), Lang.t("Dos"), Lang.t("Tres"), Lang.t("Cuatro"), Lang.t("Cinco"), Lang.t("Seis"), Lang.t("Siete"), Lang.t("Ocho"), Lang.t("Nueve"), Lang.t("Diez")]
    Component.onCompleted: Notices.unread = 0
    Connections { target: Notices; function onUnreadChanged() { if (Shell.active === "notifications") Notices.unread = 0 } }
    Keys.onDeletePressed: Notices.clear()

    // --- the sentence ------------------------------------------------------------------------------
    Column {
        x: p.mx; y: p.height * 0.17; width: p.width * 0.40; spacing: 26 * p.k
        Float {
            order: 0; depth: 0.4; width: parent.width; height: say.implicitHeight
            Txt { id: say; width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone; size: Math.round(92 * p.k); lineHeight: 0.96; font.letterSpacing: -size * 0.042; renderType: Text.CurveRendering
                text: p.list.length === 0 ? Lang.t("Todo leído.") : (p.num[p.list.length] ?? p.list.length) + (p.list.length === 1 ? Lang.t(" aviso") : Lang.t(" avisos")) }
        }
        Float {
            order: 1; depth: 0.4; width: parent.width; height: det.implicitHeight
            Txt { id: det; width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone; size: Type.title; weight: 460; tone: 1; lineHeight: 1.15
                text: { const u = p.list.filter(h => h.urgency === 2).length; if (!p.list.length) return Notices.dnd ? Lang.t("Y nadie va a interrumpirte.") : Lang.t("Lo que llegue aparecerá aquí.")
                    return (u ? (u === 1 ? Lang.t("Uno es urgente. ") : (p.num[u] ?? u) + Lang.t(" son urgentes. ")) : Lang.t("Nada urgente. ")) + Lang.t("El último, de ") + p.list[0].app + "." } }
        }
        Float {
            order: 2; depth: 0.3; width: parent.width; height: chips.height; visible: p.apps.length > 1
            Flow { id: chips; width: parent.width; spacing: 10 * p.k
                Repeater { model: p.apps; Item {
                    id: chip; required property var modelData
                    readonly property bool on: p.only === modelData.app
                    width: cr.implicitWidth + 34 * p.k; height: Theme.control
                    Rectangle { anchors.fill: parent; radius: height / 2; color: chip.on ? Theme.ink : ct.containsMouse ? Theme.washHover : Theme.wash; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                    Row { id: cr; anchors.centerIn: parent; spacing: 10 * p.k
                        AppIcon { name: chip.modelData.icon; size: 22 * p.k; visible: path !== ""; anchors.verticalCenter: parent.verticalCenter }
                        Txt { text: chip.modelData.app; weight: 540; color: chip.on ? Theme.abyss : Theme.ink }
                        Txt { text: chip.modelData.n; color: chip.on ? Theme.abyss : Theme.inkMute } }
                    Tap { id: ct; anchors.fill: parent; onClicked: p.only = chip.on ? "" : chip.modelData.app }
                } } }
        }
    }
    Float {
        order: 4; depth: 0.2; x: p.mx; width: p.width * 0.4; height: qc.implicitHeight; y: p.height - height - 72 * p.k
        Column { id: qc; spacing: 14 * p.k
            Txt { text: Lang.t("No molestar"); size: Type.lead; weight: 580 }
            Txt { text: Notices.dnd ? (Config.notifications.dndUntil > Clock.now.getTime() ? Lang.t("Hasta las ") + Qt.formatTime(new Date(Config.notifications.dndUntil), "HH:mm") + ". " : Lang.t("Hasta que lo apagues. ")) + Lang.t("Lo urgente pasa igualmente.") : Lang.t("Lo urgente pasa siempre."); tone: 1 }
            Row { spacing: 12 * p.k
                Tabs { options: [{ id: 0, text: "No" }, { id: 60, text: Lang.t("Una hora") }, { id: 240, text: Lang.t("Cuatro horas") }, { id: -1, text: Lang.t("Siempre") }]; value: Config.notifications.dnd ? -1 : Notices.dnd ? (Config.notifications.dndUntil - Clock.now.getTime() > 3600000 ? 240 : 60) : 0; onPicked: v => Notices.setDnd(v) }
                Button { glyph: "sliders"; text: Lang.t("Sonidos"); kind: "plain"; onClicked: Shell.open("settings", { page: "avisos" }) } }
        }
    }

    // --- the piles -------------------------------------------------------------------------------------
    Item {
        id: pile
        width: Math.min(640 * p.k, p.width * 0.42); height: p.height; x: p.width - width - p.mx
        Float { order: 1; depth: 0.3; y: 72 * p.k; width: parent.width; height: Theme.control; visible: p.list.length > 0; z: 2
            Button { anchors.right: parent.right; text: p.only ? Lang.t("Borrar los de ") + p.only : Lang.t("Borrar todos"); onClicked: { if (p.only) { Notices.clearApp(p.only); p.only = "" } else Notices.clear() } } }
        ListView {
            id: lv
            anchors { fill: parent; topMargin: 134 * p.k; leftMargin: -40 * p.k; rightMargin: -40 * p.k }
            leftMargin: 40 * p.k; spacing: 22 * p.k; bottomMargin: 60 * p.k; topMargin: 6 * p.k; clip: true; boundsBehavior: Flickable.DragOverBounds
            model: ScriptModel { values: p.groups.map(g => g.app) }
            remove: Transition { NumberAnimation { properties: "opacity"; to: 0; duration: Motion.quick } }
            displaced: Transition { NumberAnimation { properties: "y"; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
            delegate: Float {
                id: g
                required property string modelData
                required property int index
                readonly property var q: p.groups.find(x => x.app === modelData) ?? ({ items: [], app: modelData })
                property bool wide: p.only === modelData
                readonly property bool piled: q.items.length > 1 && !wide
                // A folded pile shows three. Those a screen can hold are made once everyone has
                // arrived, ready to spread; the rest, while it spreads.
                readonly property int ample: 14
                property int made: wide ? ample : 3
                onWideChanged: if (wide) made = Math.max(made, ample)
                Timer { interval: g.piled && g.made <= 3 ? 1000 : 16; repeat: true; running: g.made < (g.piled ? Math.min(g.ample, g.q.items.length) : g.q.items.length); onTriggered: g.made += 4 }
                order: 2 + index; depth: 0.35; width: pile.width
                height: gt.height + (piled ? (cards.rev, cards.itemAt(0)?.implicitHeight ?? 0) + Math.min(2, q.items.length - 1) * 14 * p.k : cards.sum)
                Behavior on height { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Item { id: gt; width: parent.width; height: g.q.items.length > 1 ? 40 * p.k : 0; visible: height > 0
                    Txt { x: 4 * p.k; text: g.q.app + ", " + g.q.items.length; weight: 560 }
                    Row { anchors.right: parent.right; y: -9 * p.k; spacing: 4 * p.k
                        Button { text: g.wide ? Lang.t("Plegar") : Lang.t("Desplegar"); kind: "plain"; size: 36 * p.k; onClicked: g.wide = !g.wide }
                        Button { glyph: "trash"; kind: "plain"; size: 36 * p.k; onClicked: Notices.clearApp(g.modelData) } } }
                Repeater {
                    id: cards
                    model: ScriptModel { values: g.q.items.slice(0, g.made).map(i => i.id) }
                    property int rev: 0
                    // Each card hangs from the one above, and is told which one that is once the row is in order.
                    function link() {
                        for (let i = 0; i < count; i++) { const it = itemAt(i), up = i ? itemAt(i - 1) : null; if (it && (up || !i)) it.before = up }
                        rev++
                    }
                    onItemAdded: link()
                    onItemRemoved: link()
                    readonly property Item last: { rev; return itemAt(count - 1) }
                    readonly property real sum: last ? last.rest + last.implicitHeight - gt.height + (g.q.items.length - count) * (last.implicitHeight + 12 * p.k) : 0
                    NoticeCard {
                        id: nc
                        required property string modelData
                        required property int index
                        property Item before: index > 0 ? cards.itemAt(index - 1) : null
                        onIndexChanged: Qt.callLater(cards.link)
                        readonly property real rest: before ? before.rest + before.implicitHeight + 12 * p.k : gt.height
                        e: g.q.items.find(i => i.id === modelData) ?? e
                        width: pile.width; height: g.piled && index > 0 ? cards.itemAt(0)?.implicitHeight ?? implicitHeight : implicitHeight
                        compact: g.piled && index > 0; named: g.q.items.length === 1
                        enabled: !compact; piled: g.piled; onSpread: g.wide = true
                        z: -index
                        visible: !g.piled || index < 3
                        y: g.piled ? gt.height + index * 14 * p.k : rest
                        scale: g.piled ? 1 - Math.min(index, 3) * 0.045 : 1
                        Behavior on y { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                        Behavior on scale { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                    }
                }
                Tap { visible: g.piled; z: -9; y: gt.height; width: parent.width; height: parent.height - y; onClicked: g.wide = true }
            }
        }
    }
}
