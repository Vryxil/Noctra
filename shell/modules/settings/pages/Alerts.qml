import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.notifications
    readonly property var who: [...new Set(Notices.history.map(h => h.app).filter(a => a !== "NOCTRA"))].concat(c.muted).filter((a, i, l) => l.indexOf(a) === i)
    Group {
        Line { title: Lang.t("No molestar"); hint: Notices.dnd ? (Config.notifications.dndUntil > Date.now() ? Lang.t("Hasta las ") + Qt.formatTime(new Date(Config.notifications.dndUntil), "HH:mm") : Lang.t("Hasta que lo apagues")) + Lang.t(". Las críticas siguen llegando.") : Lang.t("Silencio total salvo avisos críticos")
            Tabs { options: [{ id: 0, text: "No" }, { id: 60, text: "1 h" }, { id: 240, text: "4 h" }, { id: -1, text: Lang.t("Siempre") }]; value: Config.notifications.dnd ? -1 : Notices.dnd ? (Config.notifications.dndUntil - Date.now() > 3600000 ? 240 : 60) : 0; onPicked: v => Notices.setDnd(v) } }
        Line { title: Lang.t("Silencio a pantalla completa"); hint: Lang.t("Ni aparecen ni suenan; al salir, un solo aviso te dice qué ha llegado. Los críticos pasan siempre."); Switch { checked: p.c.quietFull; onToggled: v => Config.notifications.quietFull = v } }
        Range { title: Lang.t("Tiempo en pantalla"); value: p.c.timeout; from: 2; to: 20; step: 0.055; show: v => Math.round(v) + " s"; onMoved: v => Config.notifications.timeout = Math.round(v) }
        Line { title: Lang.t("Dónde aparecen"); Tabs { options: [{ id: "arriba-izquierda", text: Lang.t("Izquierda") }, { id: "arriba-centro", text: Lang.t("Centro") }, { id: "arriba-derecha", text: Lang.t("Derecha") }]; value: p.c.corner; onPicked: v => Config.notifications.corner = v } }
        Line { title: Lang.t("Anunciar cada canción"); hint: Lang.t("Un aviso discreto al cambiar de pista"); Switch { checked: p.c.nowPlaying; onToggled: v => Config.notifications.nowPlaying = v } }
        Range { title: Lang.t("Conservar el historial"); value: p.c.keepDays; from: 1; to: 30; step: 0.034; show: v => Math.round(v) + (Math.round(v) === 1 ? Lang.t(" día") : Lang.t(" días")); onMoved: v => Config.notifications.keepDays = Math.round(v) }
        Line { title: Lang.t("Enviar uno de prueba"); Button { text: Lang.t("Probar"); onClicked: Notices.post({ summary: Lang.t("Así suena y así se ve"), body: Lang.t("Este aviso lo has pedido tú desde Ajustes."), glyph: "bell", category: "mensaje" }) } }
    }
    Group {
        title: Lang.t("Sonidos"); note: Lang.t("Sintetizados para NOCTRA. Pulsa un nombre para escucharlo.")
        Line { title: Lang.t("Sonidos del sistema"); Switch { checked: Config.sounds.enabled; onToggled: v => Config.sounds.enabled = v } }
        Range { title: Lang.t("Volumen de los sonidos"); on: Config.sounds.enabled; value: Config.sounds.volume; onMoved: v => Config.sounds.volume = Math.round(v * 100) / 100; onReleased: Sounds.play("mensaje", true) }
        Repeater { model: Object.keys(Sounds.names); Line { required property string modelData; title: Sounds.names[modelData]; on: Config.sounds.enabled
            Button { glyph: "play"; kind: "plain"; size: 38 * Theme.k; onClicked: Sounds.play(modelData, true) }
            Switch { anchors.verticalCenter: parent.verticalCenter; checked: Config.sounds.categories[modelData] !== false; onToggled: v => { const c = Object.assign({}, Config.sounds.categories); c[modelData] = v; Config.sounds.categories = c } } } }
    }
    Group {
        visible: p.who.length > 0
        title: Lang.t("Por aplicación"); note: Lang.t("Las silenciadas van al historial sin mostrarse ni sonar.")
        Repeater { model: p.who; Line { required property string modelData; title: modelData; Switch { checked: !p.c.muted.includes(modelData); onToggled: v => Config.notifications.muted = v ? p.c.muted.filter(a => a !== modelData) : [...p.c.muted, modelData] } } }
    }
}
