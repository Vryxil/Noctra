import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Ahora": the hour as a place. A body in half-light turns with the real
// time of day; the rest floats around it. Typing anywhere looks for applications.
FocusScope {
    id: d
    readonly property real presence: 0.62
    readonly property real cover: 0.95
    readonly property real k: Theme.k
    readonly property real mx: Math.round(Math.max(56 * k, width * 0.052))
    readonly property real base: height - 64 * k                     // baseline every column hangs from

    Component.onCompleted: { Perf.light++; Agenda.refresh(false); if (Config.ui.seconds) Clock.seconds++ }
    Component.onDestruction: { Perf.light--; if (Config.ui.seconds) Clock.seconds-- }
    // The first letter already belongs to the search, and so do those typed on the way.
    Keys.onPressed: e => { if (e.text > " " && !(e.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) && e.key !== Qt.Key_Delete) { Shell.seed += e.text; if (Shell.active === "dashboard") Shell.open("launcher"); e.accepted = true } }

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
                    if (Agenda.source) p.push(n ? n + (n === 1 ? Lang.t(" evento hoy") : Lang.t(" eventos hoy")) : Lang.t("Sin eventos hoy"))
                    p.push(Notices.unread ? Notices.unread + (Notices.unread === 1 ? Lang.t(" aviso sin leer") : Lang.t(" avisos sin leer")) : Lang.t("Nada pendiente"))
                    if (Energy.hasBattery) p.push(Lang.t("Batería al ") + Math.round(Energy.level * 100) + Lang.t(" %"))
                    if (Notices.dnd) p.push(Lang.t("No molestar activo"))
                    return p.join("   ·   ")
                }
            }
        }
    }

    // --- the way to applications ---------------------------------------------------------
    Float {
        id: finderBox
        order: 3; depth: 0.5
        width: 460 * d.k; height: 56 * d.k
        x: d.width - d.mx - width; y: 508 * d.k - (d.height < 1000 * d.k ? 40 * d.k : 0)
        Pane { anchors.fill: parent; radius: height / 2; density: ft.containsMouse ? 0.72 : 0.5
            Glyph { id: fg; name: "search"; size: 20 * d.k; color: Theme.inkMute; x: 20 * d.k; anchors.verticalCenter: parent.verticalCenter }
            Txt { anchors { left: fg.right; leftMargin: 12 * d.k; verticalCenter: parent.verticalCenter } text: Lang.t("Escribe para abrir una aplicación"); size: Type.lead; tone: 2 }
            Tap { id: ft; anchors.fill: parent; onClicked: Shell.open("launcher") } }
    }

    // --- calendar ------------------------------------------------------------------------
    Float {
        order: 3; depth: 0.55
        width: 440 * d.k; height: 470 * d.k; x: d.mx; y: d.base - height
        Month { anchors.fill: parent }
    }

    // --- levels and links --------------------------------------------------------------------
    Float {
        id: col2
        order: 4; depth: 0.75
        width: 452 * d.k; height: levels.height + 18 * d.k + 176 * d.k
        x: d.mx + 440 * d.k + 24 * d.k; y: d.base - height
        Column {
            id: levels
            width: parent.width; spacing: 12 * d.k
            Level { width: parent.width; label: Audio.hasSink ? Lang.t("Volumen") : Lang.t("Sin salida de audio"); enabled: Audio.hasSink; glyph: Audio.glyph; off: Audio.muted
                value: Audio.volume; max: Audio.ceiling; reading: Audio.muted ? "silencio" : Math.round(Audio.volume * 100) + ""; onMoved: v => Audio.setVolume(v); onGlyphClicked: Audio.toggleMute() }
            Level { width: parent.width; label: Audio.hasSource ? Lang.t("Micrófono") : Lang.t("Sin micrófono"); enabled: Audio.hasSource; glyph: Audio.micGlyph; off: Audio.micMuted
                value: Audio.micVolume; reading: Audio.micMuted ? "silencio" : Math.round(Audio.micVolume * 100) + ""; onMoved: v => Audio.setMic(v); onGlyphClicked: Audio.toggleMic() }
            Level { width: parent.width; label: Light.available ? Lang.t("Brillo") : Lang.t("Brillo no regulable"); enabled: Light.available; glyph: Config.light.night ? "moon" : "sun"; reading: enabled ? Math.round(Light.value * 100) + "" : ""
                value: Light.value; onMoved: v => Light.set(Light.main, "brillo", v); onGlyphClicked: Config.light.night = !Config.light.night }
        }
        Row {
            y: levels.height + 18 * d.k; spacing: 18 * d.k
            Linked { width: (col2.width - parent.spacing) / 2; height: 176 * d.k; title: "Wi-Fi"; state_: Net.label; detail: Net.detail; glyph: Net.glyph; on: Net.wifiOn && Net.hasWifi || Net.wired !== null; can: Net.hasWifi && !Net.blocked
                onFlip: Net.setWifi(!Net.wifiOn); onMore: Shell.open("settings", { page: "red" }) }
            Linked { width: (col2.width - parent.spacing) / 2; height: 176 * d.k; title: "Bluetooth"; state_: Blue.label; glyph: "bluetooth"; on: Blue.on; can: Blue.available && !Blue.blocked
                detail: Blue.linked.length === 1 && Blue.linked[0].batteryAvailable ? Lang.t("Batería ") + Math.round(Blue.linked[0].battery * 100) + Lang.t(" %") : ""
                onFlip: Blue.set(!Blue.on); onMore: Shell.open("settings", { page: "bluetooth" }) }
        }
    }

    // --- playing now -----------------------------------------------------------------------------
    Float {
        order: 5; depth: 0.95
        width: 372 * d.k; height: Media.present ? 372 * d.k : 168 * d.k
        x: col2.x + col2.width + 24 * d.k; y: d.base - height
        NowCard { anchors.fill: parent }
    }

    // --- right side: agenda, then the machine ----------------------------------------------------------
    Float {
        order: 6; depth: 0.6
        width: Math.max(300 * d.k, d.width - d.mx - x); x: col2.x + col2.width + 24 * d.k + 372 * d.k + 24 * d.k
        y: finderBox.y + finderBox.height + 22 * d.k; height: d.base - y
        Side { anchors.fill: parent }
    }
}
