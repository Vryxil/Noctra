import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    Group {
        Line { title: Lang.t("Efectos"); hint: ({ completo: Lang.t("Cristal, profundidad con el puntero y escenas 3D"), equilibrado: Lang.t("Cristal, sin escenas 3D ni paralaje"), reducido: Lang.t("Superficies opacas y movimiento mínimo, para equipos modestos") })[Config.ui.effects]
            Tabs { options: [{ id: "completo", text: Lang.t("Completos") }, { id: "equilibrado", text: Lang.t("Equilibrados") }, { id: "reducido", text: Lang.t("Reducidos") }]; value: Config.ui.effects; onPicked: v => Config.ui.effects = v } }
        Range { title: Lang.t("Ritmo"); hint: Lang.t("En cero, nada se mueve"); value: Config.ui.motion; from: 0; to: 1.6; step: 0.0625; show: v => v < 0.05 ? Lang.t("Quieto") : v.toFixed(1) + "×"; onMoved: v => Config.ui.motion = v < 0.05 ? 0 : Math.round(v * 10) / 10 }
        Range { title: Lang.t("Transparencia"); hint: Lang.t("Cuánto deja ver el cristal"); on: Theme.glass; value: 1 - Config.ui.density; from: 0; to: 0.7; onMoved: v => Config.ui.density = Math.round((1 - v) * 100) / 100 }
    }
    Group {
        title: Lang.t("Tiempo")
        Line { title: Lang.t("Mostrar segundos"); hint: Lang.t("En Ahora; despierta el procesador cada segundo mientras está abierto"); Switch { checked: Config.ui.seconds; onToggled: v => Config.ui.seconds = v } }
        Line { title: Lang.t("La semana empieza en lunes"); Switch { checked: Config.ui.monday; onToggled: v => Config.ui.monday = v } }
    }
    Group { Line { title: Lang.t("Volver a los valores de fábrica"); Button { text: Lang.t("Restablecer"); onClicked: Config.reset("ui") } } }
}
