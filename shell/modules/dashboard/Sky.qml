import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services

// The sky of your city, now and in the hours to come. Pressed, the hours
// become days.
Pane {
    id: w
    readonly property real k: Theme.k
    readonly property bool wide: width > 600 * k
    readonly property var now: Weather.now
    readonly property bool blank: now === null
    property bool later: false            // days instead of hours
    readonly property var today: Weather.days[0] ?? null
    readonly property bool old: Weather.trouble !== "" && Clock.now.getTime() - (Weather.data?.at ?? 0) > 3600000
    readonly property string stale: Lang.t("Sin actualizar desde ") + Clock.ago(Weather.data?.at ?? 0)
    readonly property string empty: !Weather.placed ? Lang.t("Elige tu ciudad para ver el clima") : Weather.trouble || Lang.t("Mirando el cielo")
    Component.onCompleted: Weather.watchers++
    Component.onDestruction: Weather.watchers--
    radius: Theme.rLarge
    glow: 0.13

    Tap { id: tap; anchors.fill: parent; onClicked: { if (!w.blank) w.later = !w.later; else if (!Weather.placed) Shell.open("settings", { page: "clima" }); else Weather.look(true) } }

    // --- nothing to tell yet -----------------------------------------------------------------
    Column {
        visible: w.blank
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.pad }
        spacing: 6 * w.k
        Glyph { name: "cloudSun"; size: 28 * w.k; color: Theme.inkMute }
        Item { width: 1; height: 22 * w.k }
        Txt { text: Lang.t("Clima"); size: Type.title }
        Txt { text: w.empty; tone: 2; width: parent.width }
    }

    // --- the card --------------------------------------------------------------------------------
    Item {
        id: card
        visible: !w.blank
        anchors { fill: parent; leftMargin: Theme.pad; rightMargin: Theme.pad; topMargin: Theme.pad; bottomMargin: Theme.pad - 4 * w.k }
        readonly property real side: w.wide ? 236 * w.k : 0

        // Now: the number is the graphic.
        Txt { id: big; text: w.blank ? "" : Weather.deg(w.now.temp); size: w.wide ? Type.display1 : Type.head; weight: 500; font.letterSpacing: -size * 0.03; lineHeight: 0.86
            x: -2 * w.k; y: w.wide ? 58 * w.k : 0 }
        Glyph { id: g2; name: w.blank ? "" : Weather.sky(w.now.code, w.now.day); size: (w.wide ? 28 : 38) * w.k; x: w.wide ? 0 : parent.width - width; y: (w.wide ? 0 : 2) * w.k }
        Txt { id: said; text: w.blank ? "" : Weather.words(w.now.code); size: Type.lead; weight: 520
            x: w.wide ? 40 * w.k : big.width + 14 * w.k; y: w.wide ? 2 * w.k : 0; width: w.wide ? card.side - x : g2.x - x - 8 * w.k }
        Row {
            x: w.wide ? big.width + 16 * w.k : said.x; y: w.wide ? big.y + big.baselineOffset - high.baselineOffset : said.height + 2 * w.k
            spacing: 10 * w.k
            Txt { id: high; text: w.today ? Weather.deg(w.today.max) : ""; size: Type.lead; weight: 540 }
            Txt { text: w.today ? Weather.deg(w.today.min) : ""; size: Type.lead; tone: 2 }
        }
        Txt { visible: w.wide; anchors.bottom: parent.bottom; width: card.side - 16 * w.k; size: Type.caption; tone: 2
            text: w.old ? w.stale : (Config.weather.place.name ?? "") + "  ·  Open-Meteo" }

        // What comes.
        Item {
            id: ahead
            x: card.side; width: parent.width - x; height: parent.height
            Txt { id: next; y: w.wide ? 2 * w.k : 58 * w.k; width: parent.width - (w.wide ? 40 : 0) * w.k; size: Type.lead; weight: 540; text: !w.wide && w.old ? w.stale : Weather.outlook }
            Txt { visible: w.wide; anchors { top: next.bottom; topMargin: 5 * w.k } width: parent.width; size: Type.caption; tone: 1
                text: w.blank ? "" : Lang.t("Sensación ") + Weather.deg(w.now.feels) + "   ·   " + Lang.t("Viento ") + Weather.speed(w.now.wind) + "   ·   " + Lang.t("Humedad ") + Math.round(w.now.damp) + Lang.t(" %") }
            Glyph { visible: w.wide; anchors.right: parent.right; y: 2 * w.k; name: w.later ? "clock" : "calendar"; size: 22 * w.k; color: tap.containsMouse ? Theme.ink : Theme.inkMute
                Behavior on color { ColorAnimation { duration: Motion.quick } } }

            component Slot: Column {
                id: sl
                property string head; property string sky; property string figure; property string foot; property color tint: Theme.inkMute
                width: ahead.width / 6; spacing: 6 * w.k
                Txt { anchors.horizontalCenter: parent.horizontalCenter; text: sl.head; size: Type.caption; tone: 2 }
                Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: sl.sky; size: 24 * w.k; color: Theme.inkSoft }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; text: sl.figure; weight: 540 }
                // Its place is kept when there is nothing to say, so the row stays level.
                Txt { anchors.horizontalCenter: parent.horizontalCenter; text: sl.foot || " "; size: Type.caption; color: sl.tint }
            }
            // One leaves and the other takes its place, a little to the side.
            component Reel: Row {
                property bool on; property real from
                anchors.bottom: parent.bottom
                x: on ? 0 : from; opacity: on ? 1 : 0; visible: opacity > 0
                Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Behavior on opacity { NumberAnimation { duration: Motion.quick } }
            }
            Reel {
                on: !w.later; from: -18 * w.k
                Repeater { model: Weather.ahead.filter((h, i) => i % 2 === 0).slice(0, 6)
                    Slot { required property var modelData; head: modelData.t.slice(11); sky: Weather.sky(modelData.code, modelData.day); figure: Weather.deg(modelData.temp); foot: modelData.rain >= 20 ? modelData.rain + Lang.t(" %") : ""; tint: Theme.accent } }
            }
            Reel {
                on: w.later; from: 18 * w.k
                Repeater { model: Weather.days.slice(1, 7)
                    Slot { required property var modelData; head: { const p = modelData.d.split("-"); return Lang.locale.dayName(new Date(p[0], p[1] - 1, p[2]).getDay(), Locale.LongFormat).slice(0, 3) }
                        sky: Weather.sky(modelData.code, true); figure: Weather.deg(modelData.max); foot: Weather.deg(modelData.min) } }
            }
        }
    }
}
