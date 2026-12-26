import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Ahora": the hour as a place. A body in half-light turns with the real
// time of day; the rest floats around it. Typing anywhere opens applications.
FocusScope {
    id: d
    readonly property real presence: 0.62
    readonly property real cover: 0.95
    readonly property real k: Theme.k
    readonly property real mx: Math.round(Math.max(56 * k, width * 0.052))
    readonly property real base: height - 64 * k                     // baseline every column hangs from
    property string query: ""
    readonly property bool searching: query !== ""

    Component.onCompleted: { Perf.light++; Agenda.refresh(false); if (Config.ui.seconds) Clock.seconds++ }
    Component.onDestruction: { Perf.light--; if (Config.ui.seconds) Clock.seconds-- }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape && searching) { query = ""; finder.text = ""; e.accepted = true }
        else if (e.text && e.text >= " " && !(e.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) && !finder.input.activeFocus) { finder.input.forceActiveFocus(); finder.text += e.text; query = finder.text; e.accepted = true }
    }

    // --- the light -------------------------------------------------------------
    Float {
        order: 0; depth: -0.9; travel: 0
        width: 640 * d.k; height: width
        x: d.width - width - d.mx * 0.35; y: -96 * d.k
        Orb {
            anchors.fill: parent; live: Shell.shown; unrest: 0.06; speed: 0.6
            // 6:00 dawn on the left, 18:00 dusk on the right, night from behind.
            readonly property real h24: Clock.now.getHours() + Clock.now.getMinutes() / 60
            angle: (h24 - 6) * 15
            front: h24 > 6 && h24 < 18 ? 0.45 : 0.10
        }
    }

    // --- the hour ----------------------------------------------------------------
    Float {
        id: hourBox
        order: 1; depth: 0.25; x: d.mx - 12 * d.k; y: 70 * d.k
        width: hour.implicitWidth; height: hour.implicitHeight * 0.86
        opacity: d.searching ? 0.25 : Math.min(1, r * 1.25)
        Txt { id: hour; text: Clock.time; size: Type.giant; weight: 500; font.letterSpacing: -Type.giant * 0.042; lineHeight: 0.86 }
        Txt {
            visible: Config.ui.seconds; text: Clock.ss; size: Type.head; tone: 2; weight: 500
            anchors { left: hour.right; leftMargin: 22 * d.k; bottom: hour.bottom; bottomMargin: 44 * d.k }
        }
    }
    Float {
        order: 2; depth: 0.35; x: d.mx; y: hourBox.y + hourBox.height + 6 * d.k
        width: 900 * d.k; height: 90 * d.k
        Column {
            spacing: 8 * d.k
            Txt { text: { const s = Clock.date; return s[0].toUpperCase() + s.slice(1) } size: Math.round(34 * d.k); weight: 520 }
            Txt {
                size: Type.lead; tone: 1; width: 860 * d.k
                text: {
                    const p = [], today = Clock.now.getFullYear() + "-" + (Clock.now.getMonth() + 1) + "-" + Clock.now.getDate(), n = Agenda.days[today] ?? 0
                    if (Agenda.source) p.push(n ? n + (n === 1 ? " evento hoy" : " eventos hoy") : "Sin eventos hoy")
                    p.push(Notices.unread ? Notices.unread + (Notices.unread === 1 ? " aviso sin leer" : " avisos sin leer") : "Nada pendiente")
                    if (Energy.hasBattery) p.push("Batería al " + Math.round(Energy.level * 100) + " %")
                    if (Notices.dnd) p.push("No molestar activo")
                    return p.join("   ·   ")
                }
            }
        }
    }

    // --- search and launch -------------------------------------------------------------
    Float {
        id: finderBox
        order: 3; depth: 0.5
        width: 460 * d.k; height: 56 * d.k
        x: d.width - d.mx - width; y: 508 * d.k - (d.height < 1000 * d.k ? 40 * d.k : 0)
        Pane { anchors.fill: parent; radius: height / 2; density: 0.5
            Field {
                id: finder
                anchors.fill: parent; glyph: "search"; fontSize: Type.lead
                placeholder: "Escribe para abrir una aplicación"
                onEdited: t => d.query = t
                onAccepted: if (results.hits.length) d.launch(results.hits[results.index])
                input.Keys.onDownPressed: results.index = Math.min(results.hits.length - 1, results.index + 1)
                input.Keys.onUpPressed: results.index = Math.max(0, results.index - 1)
            }
        }
    }
    function launch(a) { if (a) { Shell.launch(a); Shell.close() } }
    function norm(s) { return String(s ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }

    // --- calendar ------------------------------------------------------------------------
    Float {
        order: 3; depth: 0.55
        width: 440 * d.k; height: 470 * d.k; x: d.mx; y: d.base - height
        visible: !d.searching
        Month { anchors.fill: parent }
    }

    // --- levels and links --------------------------------------------------------------------
    Float {
        id: col2
        order: 4; depth: 0.75
        width: 452 * d.k; height: levels.height + 18 * d.k + 176 * d.k
        x: d.mx + 440 * d.k + 24 * d.k; y: d.base - height
        visible: !d.searching
        Column {
            id: levels
            width: parent.width; spacing: 12 * d.k
            Level { width: parent.width; label: Audio.hasSink ? "Volumen" : "Sin salida de audio"; enabled: Audio.hasSink; glyph: Audio.muted ? "mute" : Audio.volume < 0.4 ? "speakerLow" : "speaker"; off: Audio.muted
                value: Audio.volume; max: Audio.ceiling; reading: Audio.muted ? "silencio" : Math.round(Audio.volume * 100) + ""; onMoved: v => Audio.setVolume(v); onGlyphClicked: Audio.toggleMute() }
            Level { width: parent.width; label: Audio.hasSource ? "Micrófono" : "Sin micrófono"; enabled: Audio.hasSource; glyph: Audio.micMuted ? "micOff" : "mic"; off: Audio.micMuted
                value: Audio.micVolume; reading: Audio.micMuted ? "silencio" : Math.round(Audio.micVolume * 100) + ""; onMoved: v => Audio.setMic(v); onGlyphClicked: Audio.toggleMic() }
            Level { width: parent.width; label: Light.available ? "Brillo" : "Brillo no regulable"; enabled: Light.available; glyph: Config.light.night ? "moon" : "sun"; reading: enabled ? Math.round(Light.value * 100) + "" : ""
                value: Light.value; onMoved: v => Light.set(Light.main, "brillo", v); onGlyphClicked: Config.light.night = !Config.light.night }
        }
        Row {
            y: levels.height + 18 * d.k; spacing: 18 * d.k
            Linked { width: (col2.width - parent.spacing) / 2; height: 176 * d.k; title: "Wi-Fi"; state_: Net.label; detail: Net.detail; glyph: Net.glyph; on: Net.wifiOn && Net.hasWifi || Net.wired !== null; can: Net.hasWifi && !Net.blocked
                onFlip: Net.setWifi(!Net.wifiOn); onMore: Shell.open("settings", { page: "red" }) }
            Linked { width: (col2.width - parent.spacing) / 2; height: 176 * d.k; title: "Bluetooth"; state_: Blue.label; glyph: "bluetooth"; on: Blue.on; can: Blue.available && !Blue.blocked
                detail: Blue.linked.length === 1 && Blue.linked[0].batteryAvailable ? "Batería " + Math.round(Blue.linked[0].battery * 100) + " %" : ""
                onFlip: Blue.set(!Blue.on); onMore: Shell.open("settings", { page: "bluetooth" }) }
        }
    }

    // --- playing now -----------------------------------------------------------------------------
    Float {
        order: 5; depth: 0.95
        width: 372 * d.k; height: Media.present ? 372 * d.k : 168 * d.k
        x: col2.x + col2.width + 24 * d.k; y: d.base - height
        visible: !d.searching
        NowCard { anchors.fill: parent }
    }

    // --- right side: agenda, then the machine ----------------------------------------------------------
    Float {
        order: 6; depth: 0.6
        width: Math.max(300 * d.k, d.width - d.mx - x); x: col2.x + col2.width + 24 * d.k + 372 * d.k + 24 * d.k
        y: finderBox.y + finderBox.height + 22 * d.k; height: d.base - y
        visible: !d.searching
        Side { anchors.fill: parent }
    }

    // --- results replace the lower half while searching --------------------------------------------------
    Item {
        id: results
        property int index: 0
        readonly property var hits: {
            if (!d.searching) return []
            const q = d.norm(d.query)
            const s = a => { const n = d.norm(a.name); return n.startsWith(q) ? 0 : n.split(/\s+/).some(w => w.startsWith(q)) ? 1 : n.includes(q) ? 2 : d.norm(a.genericName + " " + a.keywords.join(" ") + " " + a.comment).includes(q) ? 3 : 9 }
            return DesktopEntries.applications.values.filter(a => !a.noDisplay).map(a => ({ a: a, s: s(a) })).filter(x => x.s < 9).sort((x, y) => x.s - y.s || x.a.name.localeCompare(y.a.name)).slice(0, 6).map(x => x.a)
        }
        onHitsChanged: index = 0
        visible: d.searching
        width: 760 * d.k; x: d.width - d.mx - width; y: finderBox.y + finderBox.height + 26 * d.k; height: d.base - y
        Column {
            width: parent.width
            Txt { visible: results.hits.length === 0; text: "Ninguna aplicación se llama así"; size: Type.title; tone: 2; horizontalAlignment: Text.AlignRight; width: parent.width }
            Repeater {
                model: results.hits
                Item {
                    id: hit
                    required property var modelData
                    required property int index
                    readonly property bool on: index === results.index
                    width: parent.width; height: (on ? 92 : 58) * d.k
                    Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                    AppIcon { id: ic; entry: hit.modelData; size: (hit.on ? 56 : 30) * d.k; anchors { right: parent.right; verticalCenter: parent.verticalCenter } }
                    Column {
                        anchors { right: ic.left; rightMargin: 20 * d.k; verticalCenter: parent.verticalCenter }
                        Txt { anchors.right: parent.right; text: hit.modelData.name; size: hit.on ? Type.head : Type.title; tone: hit.on ? 0 : 2; weight: 540
                            Behavior on size { NumberAnimation { duration: Motion.quick } } }
                        Txt { anchors.right: parent.right; visible: hit.on && text !== ""; text: hit.modelData.comment || hit.modelData.genericName; tone: 2; width: Math.min(implicitWidth, 560 * d.k) }
                    }
                    Tap { anchors.fill: parent; onEntered: results.index = hit.index; onClicked: d.launch(hit.modelData) }
                }
            }
        }
    }
}
