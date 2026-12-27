import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services

// A month as falling light: what has passed sinks into shade, this week is a
// lit band, today is the source.
Pane {
    id: m
    radius: Theme.rLarge
    glow: 0.13
    property int shift: 0
    readonly property real k: Theme.k
    readonly property date first: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + shift, 1)
    readonly property int lead: (first.getDay() + (Config.ui.monday ? 6 : 0)) % 7
    readonly property int count: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    readonly property int today: shift === 0 ? Clock.now.getDate() : -1
    readonly property int rows: Math.ceil((lead + count) / 7)
    readonly property real cw: (width - 2 * Theme.pad) / 7
    readonly property real headroom: 112 * k
    readonly property real rh: (height - headroom - 48 * k - 18 * k) / 6
    WheelHandler { onWheel: e => m.shift += e.angleDelta.y < 0 ? 1 : -1 }

    Txt { id: name; x: Theme.pad + 6 * m.k; y: 24 * m.k; size: Math.round(34 * m.k); weight: 560
        text: { const s = Lang.locale.standaloneMonthName(m.first.getMonth(), Locale.LongFormat); return s[0].toUpperCase() + s.slice(1) } }
    Txt { anchors { left: name.right; leftMargin: 10 * m.k; baseline: name.baseline } text: m.first.getFullYear(); size: Type.lead; tone: 2; visible: m.first.getFullYear() !== Clock.now.getFullYear() }
    Row {
        anchors { right: parent.right; rightMargin: Theme.pad - 6 * m.k; verticalCenter: name.verticalCenter }
        Button { visible: m.shift !== 0; text: Lang.t("Hoy"); kind: "plain"; size: 36 * m.k; onClicked: m.shift = 0 }
        Button { glyph: "left"; kind: "plain"; size: 36 * m.k; onClicked: m.shift-- }
        Button { glyph: "right"; kind: "plain"; size: 36 * m.k; onClicked: m.shift++ }
    }
    Repeater {
        model: 7
        Txt {
            required property int index
            readonly property int day: (index + (Config.ui.monday ? 1 : 0)) % 7
            x: Theme.pad + index * m.cw; y: 80 * m.k; width: m.cw; horizontalAlignment: Text.AlignHCenter
            text: Lang.locale.dayName(day, Locale.LongFormat).slice(0, 2); size: Type.caption; tone: 2
        }
    }
    Rectangle {
        visible: m.today > 0
        readonly property int row: Math.floor((m.lead + m.today - 1) / 7)
        x: Theme.pad - 6 * m.k; width: parent.width - 2 * x; height: m.rh; y: m.headroom + row * m.rh; radius: height / 2
        color: Theme.wash
    }
    Repeater {
        model: m.count
        Item {
            id: cell
            required property int index
            readonly property int n: index + 1
            readonly property int slot: m.lead + index
            readonly property bool now: n === m.today
            readonly property bool past: m.shift < 0 || (m.shift === 0 && n < m.today)
            readonly property bool rest: { const w = new Date(m.first.getFullYear(), m.first.getMonth(), n).getDay(); return w === 0 || w === 6 }
            readonly property int marks: Agenda.days[m.first.getFullYear() + "-" + (m.first.getMonth() + 1) + "-" + n] ?? 0
            x: Theme.pad + (slot % 7) * m.cw; y: m.headroom + Math.floor(slot / 7) * m.rh; width: m.cw; height: m.rh
            Rectangle { visible: cell.now; anchors.centerIn: parent; width: m.rh; height: width; radius: width / 2; color: Theme.accent }
            Txt {
                anchors.centerIn: parent; text: cell.n; size: Type.lead; weight: cell.now ? 640 : 480
                color: cell.now ? Theme.accentInk : cell.past ? Theme.alpha(Theme.ink, 0.28) : cell.rest ? Theme.inkMute : Theme.ink
            }
            Rectangle { visible: cell.marks > 0; width: 5 * m.k; height: width; radius: width / 2; color: cell.now ? Theme.accentInk : Theme.accent; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 * m.k } }
        }
    }
    Txt {
        anchors { left: parent.left; leftMargin: Theme.pad + 6 * m.k; bottom: parent.bottom; bottomMargin: 20 * m.k }
        size: Type.caption; tone: 2
        text: {
            const n = Clock.now, y0 = new Date(n.getFullYear(), 0, 1), doy = Math.floor((new Date(n.getFullYear(), n.getMonth(), n.getDate()) - y0) / 86400000 + 0.5) + 1
            const t = new Date(n); t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7)
            const w = 1 + Math.round((t - new Date(t.getFullYear(), 0, 4)) / 604800000)
            return Lang.t("Semana ") + w + Lang.t(", día ") + doy + Lang.t(" del año")
        }
    }
}
