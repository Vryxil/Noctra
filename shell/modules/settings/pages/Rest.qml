import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.lock
    readonly property var mins: [{ id: 0, text: "Nunca" }, { id: 2, text: "2 min" }, { id: 5, text: "5 min" }, { id: 10, text: "10 min" }, { id: 15, text: "15 min" }, { id: 30, text: "30 min" }]
    Group {
        title: "Perfil"; note: Energy.supported ? "" : "power-profiles-daemon: " + (Energy.profile.reason ?? "no disponible")
        Line { visible: Energy.supported; title: Energy.info[Energy.active]?.name ?? Energy.active; hint: Energy.info[Energy.active]?.hint ?? ""; Tabs { options: Energy.profiles.map(i => ({ id: i, text: Energy.info[i]?.name ?? i })); value: Energy.active; onPicked: v => Energy.set(v) } }
        Line { visible: !Energy.supported; title: "No se pueden cambiar los perfiles"; Button { text: "Saber más"; onClicked: Shell.open("power") } }
    }
    Group {
        title: "Cuando no estás"
        Line { title: "Bloquear tras"; Tabs { options: p.mins; value: p.c.afterMinutes; onPicked: v => Config.lock.afterMinutes = v } }
        Line { title: "Apagar la pantalla tras"; Tabs { options: p.mins; value: p.c.screenOffMinutes; onPicked: v => Config.lock.screenOffMinutes = v } }
        Line { title: "Bloquear antes de suspender"; Switch { checked: p.c.beforeSleep; onToggled: v => Config.lock.beforeSleep = v } }
        Line { title: "Mantener despierto"; hint: "Hasta que lo apagues o cierres sesión"; Switch { checked: Idle.awake; onToggled: v => Idle.awake = v } }
    }
    Group {
        title: "Pantalla de bloqueo"
        Line { title: "Mostrar el contenido de los avisos"; hint: "Apagado, solo se ve cuántos hay"; Switch { checked: p.c.preview; onToggled: v => Config.lock.preview = v } }
        Line { title: "Bloquear ahora"; hint: "Super + L"; Button { text: "Bloquear"; glyph: "lock"; onClicked: Shell.lock() } }
    }
}
