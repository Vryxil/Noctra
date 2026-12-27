import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// Loose text on the dark side of the screen: what comes next, how the machine
// is doing, and the few things worth one tap.
Item {
    id: s
    readonly property real k: Theme.k
    readonly property bool busy: next.length > 0
    readonly property real foot: height - figs.y        // what the figures and buttons take
    readonly property var next: {
        const t0 = new Date(Clock.now.getFullYear(), Clock.now.getMonth(), Clock.now.getDate()), hm = Clock.time
        return Agenda.events.filter(e => e.when > t0 || (e.when.getTime() === t0.getTime() && (!e.end || e.end >= hm))).slice(0, 3)
    }
    function when(e) {
        const t0 = new Date(Clock.now.getFullYear(), Clock.now.getMonth(), Clock.now.getDate()), n = Math.round((e.when - t0) / 86400000)
        const day = n <= 0 ? Lang.t("Hoy") : n === 1 ? Lang.t("Mañana") : n < 7 ? (d => d[0].toUpperCase() + d.slice(1))(Lang.locale.dayName(e.when.getDay(), Locale.LongFormat)) : e.when.getDate() + " " + Lang.locale.standaloneMonthName(e.when.getMonth(), Locale.ShortFormat)
        return day + (e.start ? ", " + e.start : "")
    }

    Column {
        id: agenda
        width: parent.width; y: 6 * s.k; spacing: 14 * s.k
        visible: s.next.length > 0
        Repeater {
            model: s.next
            Row {
                required property var modelData
                required property int index
                spacing: 14 * s.k; width: parent.width
                Rectangle { width: 4 * s.k; height: ev.height; radius: 2; color: index === 0 ? Theme.accent : Theme.alpha(Theme.ink, 0.18) }
                Column { id: ev; width: parent.width - 20 * s.k; spacing: 2
                    Txt { text: modelData.title; size: Type.lead; weight: 540; width: parent.width; tone: index === 0 ? 0 : 1 }
                    Txt { text: s.when(modelData) + (modelData.place ? "  ·  " + modelData.place : ""); size: Type.caption; tone: 2; width: parent.width } }
            }
        }
    }

    // Three figures, no gauges: the number is the graphic.
    Row {
        id: figs
        anchors { left: parent.left; right: parent.right; bottom: acts.top; bottomMargin: 26 * s.k }
        component Fig: Column {
            property string v; property string u; property string t; property real load: 0
            width: figs.width / 3; spacing: 0
            Row { spacing: 3 * s.k
                Txt { id: big; text: parent.parent.v; size: Type.head; weight: 520; color: parent.parent.load > 0.85 ? Theme.crit : Theme.ink; Behavior on color { ColorAnimation { duration: Motion.base } } }
                Txt { anchors.baseline: big.baseline; text: parent.parent.u; size: Type.body; tone: 2 } }
            Txt { text: parent.t; size: Type.caption; tone: 2 }
        }
        readonly property var temp: Perf.now.cpu?.temp
        Fig { v: Perf.warm ? Math.round((Perf.now.cpu.load ?? 0) * 100) + "" : "–"; u: "%"; t: Lang.t("Procesador"); load: Perf.now.cpu.load ?? 0 }
        Fig { v: Perf.warm ? (Perf.now.mem.used / 1073741824).toFixed(1) : "–"; u: "GB"; t: Lang.t("Memoria"); load: Perf.now.mem.used / Perf.now.mem.total }
        Fig { v: figs.temp > 0 ? Math.round(figs.temp) + "" : Perf.now.uptime ? Math.floor(Perf.now.uptime / 3600) + "" : "–"; u: figs.temp > 0 ? "°C" : "h"; t: figs.temp > 0 ? Lang.t("Temperatura") : Lang.en ? "Uptime" : Lang.t("Encendido") ; load: figs.temp > 0 ? (figs.temp - 40) / 60 : 0 }
    }
    Tap { anchors.fill: figs; onClicked: Shell.open("performance") }

    Flow {
        id: acts
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        spacing: 10 * s.k
        Button { text: Notices.dnd ? Lang.t("No molestar") : Lang.t("Avisos activos"); glyph: Notices.dnd ? "bellOff" : "bell"; active: Notices.dnd; onClicked: Notices.setDnd(Notices.dnd ? 0 : -1); onAlternate: Shell.open("notifications") }
        Button { text: Lang.t("Despierto"); glyph: "coffee"; active: Idle.awake; onClicked: Idle.awake = !Idle.awake }
        Button { text: Lang.t("Ajustes"); glyph: "sliders"; onClicked: Shell.open("settings") }
        Button { glyph: "lock"; onClicked: Shell.lock() }
        Button { glyph: "power"; kind: "danger"; onClicked: Shell.open("power", { page: "sesion" }) }
    }
}
