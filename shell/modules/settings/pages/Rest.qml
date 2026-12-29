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
    readonly property var mins: [{ id: 0, text: Lang.t("Nunca") }, { id: 2, text: "2 min" }, { id: 5, text: "5 min" }, { id: 10, text: "10 min" }, { id: 15, text: "15 min" }, { id: 30, text: "30 min" }]
    Group {
        title: Lang.t("Perfil"); note: Energy.supported ? "" : "power-profiles-daemon: " + Lang.said(Energy.profile.reason ?? Lang.t("no disponible"))
        Line { visible: Energy.supported; title: Energy.info[Energy.active]?.name ?? Energy.active; hint: Energy.info[Energy.active]?.hint ?? ""; Tabs { options: Energy.profiles.map(i => ({ id: i, text: Energy.info[i]?.name ?? i })); value: Energy.active; onPicked: v => Energy.set(v) } }
        Line { visible: !Energy.supported; title: Lang.t("No se pueden cambiar los perfiles"); Button { text: Lang.t("Saber más"); onClicked: Shell.open("power") } }
    }
    Group {
        title: Lang.t("Cuando no estás")
        Line { title: Lang.t("Bloquear tras"); Tabs { options: p.mins; value: p.c.afterMinutes; onPicked: v => Config.lock.afterMinutes = v } }
        Line { title: Lang.t("Apagar la pantalla tras"); Tabs { options: p.mins; value: p.c.screenOffMinutes; onPicked: v => Config.lock.screenOffMinutes = v } }
        Line { title: Lang.t("Bloquear antes de suspender"); Switch { checked: p.c.beforeSleep; onToggled: v => Config.lock.beforeSleep = v } }
        Line { title: Lang.t("Mantener despierto"); hint: Lang.t("Hasta que lo apagues o cierres sesión"); Switch { checked: Idle.awake; onToggled: v => Idle.awake = v } }
    }
    Group {
        title: Lang.t("Pantalla de bloqueo")
        Line { title: Lang.t("Apagarla tras"); hint: Lang.t("Sin tocar nada mientras está bloqueada"); Tabs { options: [p.mins[0], { id: 1, text: "1 min" }, ...p.mins.slice(1)]; value: p.c.lockedOffMinutes; onPicked: v => Config.lock.lockedOffMinutes = v } }
        Line { title: Lang.t("Mostrar el contenido de los avisos"); hint: Lang.t("Apagado, no se ve que haya ninguno"); Switch { checked: p.c.preview; onToggled: v => Config.lock.preview = v } }
        Line { title: Lang.t("Bloquear ahora"); hint: "Super + L"; Button { text: Lang.t("Bloquear"); glyph: "lock"; onClicked: Shell.lock() } }
    }
    Group {
        title: Lang.t("Permisos")
        Line { title: Lang.t("Pedir la contraseña de administrador"); hint: Lang.t("Cuando una aplicación la necesita. Apagado, vuelve el programa de antes al iniciar sesión"); Switch { checked: p.c.agent; onToggled: v => Config.lock.agent = v } }
    }
}
