import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Energía": three words and one body of light. The light is the profile:
// dim and still, balanced, or full and restless.
FocusScope {
    id: p
    readonly property real presence: 0.36
    readonly property real cover: 0.98
    readonly property real k: Theme.k
    readonly property real mx: Math.max(64 * k, width * 0.08)
    property string page: Shell.intent.page === "sesion" ? "sesion" : "perfil"
    readonly property var acts: [
        { id: "suspend", text: "Suspender", hint: Config.lock.beforeSleep ? "Bloquea y duerme. Vuelves donde estabas." : "Duerme. Vuelves donde estabas.", sure: false },
        { id: "reboot", text: "Reiniciar", hint: "Cierra todo y arranca de nuevo.", sure: true },
        { id: "poweroff", text: "Apagar", hint: "Cierra todo y apaga el equipo.", sure: true },
        { id: "logout", text: "Cerrar sesión", hint: "Vuelve a la pantalla de acceso.", sure: true }
    ]
    readonly property var words: page === "sesion" ? acts : Energy.supported ? Energy.profiles.slice().reverse().map(i => ({ id: i, text: Energy.info[i]?.name ?? i, hint: Energy.info[i]?.hint ?? "" })) : []
    property int cur: page === "sesion" ? 0 : Math.max(0, words.findIndex(w => w.id === Energy.active))
    property string armed: ""
    onPageChanged: armed = ""
    Timer { id: relax; interval: 3500; onTriggered: p.armed = "" }
    function act(w) {
        if (page === "perfil") return Energy.set(w.id)
        if (w.sure && armed !== w.id) { armed = w.id; relax.restart(); return }
        Shell.close(); Idle[w.id]()
    }
    Keys.onUpPressed: if (words.length) cur = (cur + words.length - 1) % words.length
    Keys.onDownPressed: if (words.length) cur = (cur + 1) % words.length
    Keys.onReturnPressed: if (words[cur]) act(words[cur])
    Keys.onTabPressed: page = page === "perfil" ? "sesion" : "perfil"

    // --- the light -----------------------------------------------------------------------------
    readonly property real force: page === "sesion" ? 0.16 : !Energy.supported ? 0.12 : Energy.active === "performance" ? 1 : Energy.active === "balanced" ? 0.55 : 0.2
    Float {
        order: 0; depth: -0.35; travel: 70 * p.k
        width: Math.min(p.height * 0.98, p.width * 0.56); height: width; x: p.width - width * 0.80; y: (p.height - height) / 2 - 20 * p.k
        Orb {
            anchors.fill: parent
            property real f: p.force
            Behavior on f { NumberAnimation { duration: 1400; easing.type: Easing.InOutCubic } }
            angle: 150 - f * 70; front: -0.25 + f * 1.15; unrest: 0.04 + f * 0.6; halo: 0.35 + f * 0.85; speed: 0.3 + f * 1.4
            live: Shell.shown && Theme.deep && p.force > 0.5
        }
    }

    // --- the words ---------------------------------------------------------------------------------
    Float { order: 1; depth: 0.3; x: p.mx; y: 72 * p.k; width: tb.implicitWidth; height: tb.implicitHeight
        Tabs { id: tb; options: [{ id: "perfil", text: "Perfil" }, { id: "sesion", text: "Sesión" }]; value: p.page; onPicked: v => p.page = v } }
    Column {
        id: list
        x: p.mx; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -24 * p.k; spacing: 6 * p.k
        Repeater {
            model: p.words.length
            Float {
                id: w
                required property int index
                readonly property var q: p.words[index] ?? ({ text: "", hint: "", id: "" })
                readonly property bool on: p.page === "perfil" ? q.id === Energy.active : index === p.cur
                readonly property bool lit: on || wt.containsMouse || index === p.cur
                order: 2 + index; depth: 0.5; width: p.width * 0.6; height: word.height + (on ? sub.implicitHeight + 16 * p.k : 0)
                Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Txt { id: word; text: w.q.text; size: Math.round(112 * p.k); weight: w.on ? 600 : 520; font.letterSpacing: -size * 0.045; height: size * 1.12; renderType: Text.CurveRendering
                    color: p.armed === w.q.id ? Theme.crit : w.on ? Theme.ink : Theme.alpha(Theme.ink, w.lit ? 0.55 : 0.24); Behavior on color { ColorAnimation { duration: Motion.base } } }
                Txt { id: sub; x: 8 * p.k; anchors.top: word.bottom; opacity: w.on ? 1 : 0; size: Type.lead; tone: 1; text: p.armed === w.q.id ? "Pulsa otra vez para confirmar" : w.q.hint; Behavior on opacity { NumberAnimation { duration: Motion.quick } } }
                Tap { id: wt; width: word.implicitWidth; height: word.height; onClicked: { p.cur = w.index; p.act(w.q) } onContainsMouseChanged: if (containsMouse && p.page === "sesion") p.cur = w.index }
            }
        }
    }
    // When the service is missing: say so, and how to get it.
    Float {
        id: none
        visible: p.page === "perfil" && !Energy.supported
        order: 2; depth: 0.4; x: p.mx; y: p.height * 0.28; width: 760 * p.k; height: nc.implicitHeight
        readonly property string fix: /install|not found|not provided|no instalado|ServiceUnknown/i.test(Energy.profile.reason ?? "") ? "sudo pacman -S power-profiles-daemon\nsudo systemctl enable --now power-profiles-daemon" : "sudo systemctl enable --now power-profiles-daemon"
        Column {
            id: nc; width: parent.width; spacing: 18 * p.k
            Txt { text: "Los perfiles no están disponibles"; size: Type.display1; width: parent.width; wrapMode: Text.WordWrap; lineHeight: 0.98; renderType: Text.CurveRendering }
            Txt { text: "power-profiles-daemon no responde: " + (Energy.profile.reason ?? ""); size: Type.lead; tone: 1; width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone }
            Row { spacing: 14 * p.k
                Rectangle { width: cmd.implicitWidth + 40 * p.k; height: cmd.implicitHeight + 28 * p.k; radius: Theme.rSmall; color: Theme.alpha(Theme.abyss, 0.5); Txt { id: cmd; anchors.centerIn: parent; text: none.fix; font.family: Type.mono; elide: Text.ElideNone; lineHeight: 1.35 } }
                Button { anchors.verticalCenter: parent.verticalCenter; glyph: "copy"; text: "Copiar"; onClicked: Clips.text(none.fix) } }
        }
    }
    Txt { visible: Energy.failure !== ""; x: p.mx; anchors { top: list.bottom; topMargin: 20 * p.k } text: "No se pudo cambiar: " + Energy.failure; color: Theme.crit }

    // --- the reserve -----------------------------------------------------------------------------------
    Float {
        order: 6; depth: 0.2; x: p.mx; width: p.width - 2 * p.mx; height: 64 * p.k; y: p.height - height - 60 * p.k
        Row {
            spacing: 48 * p.k; anchors.bottom: parent.bottom
            component Fact: Column { property string t; property string v; visible: v !== ""; spacing: 0; Txt { text: parent.v; size: Type.title; weight: 560 } Txt { text: parent.t; size: Type.caption; tone: 1 } }
            Fact { v: Energy.hasBattery ? Math.round(Energy.level * 100) + " %" : ""; t: Energy.remaining }
            Fact { v: Energy.hasBattery && Energy.watts > 0.1 ? Energy.watts.toFixed(1) + " W" : ""; t: Energy.charging ? "Entrando" : "Consumo del equipo" }
            Fact { v: Energy.health > 0 ? Math.round(Energy.health) + " %" : ""; t: "Salud de la batería" }
            Fact { v: Energy.hasBattery ? "" : "Red eléctrica"; t: "Sin batería en este equipo" }
            Fact { v: Energy.profile.degraded ? ({ "lap-detected": "Limitado", "high-operating-temperature": "Limitado" })[Energy.profile.degraded] ?? "Limitado" : ""; t: Energy.profile.degraded === "lap-detected" ? "El equipo está sobre las piernas" : "Temperatura alta" }
            Repeater { model: Energy.peripherals; Fact { required property var modelData; v: Math.round(modelData.percentage * 100) + " %"; t: modelData.model || "Dispositivo" } }
        }
    }
}
