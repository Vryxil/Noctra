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
        Line { title: "Efectos"; hint: ({ completo: "Cristal, profundidad con el puntero y escenas 3D", equilibrado: "Cristal, sin escenas 3D ni paralaje", reducido: "Superficies opacas y movimiento mínimo, para equipos modestos" })[Config.ui.effects]
            Tabs { options: [{ id: "completo", text: "Completos" }, { id: "equilibrado", text: "Equilibrados" }, { id: "reducido", text: "Reducidos" }]; value: Config.ui.effects; onPicked: v => Config.ui.effects = v } }
        Range { title: "Ritmo"; hint: "En cero, nada se mueve"; value: Config.ui.motion; from: 0; to: 1.6; step: 0.0625; show: v => v < 0.05 ? "Quieto" : v.toFixed(1) + "×"; onMoved: v => Config.ui.motion = v < 0.05 ? 0 : Math.round(v * 10) / 10 }
        Range { title: "Transparencia"; hint: "Cuánto deja ver el cristal"; on: Theme.glass; value: 1 - Config.ui.density; from: 0; to: 0.7; onMoved: v => Config.ui.density = Math.round((1 - v) * 100) / 100 }
    }
    Group {
        title: "Panel superior"
        Line { title: "Presencia"; hint: ({ fija: "Siempre a la vista, reserva su espacio", auto: "Aparece al llevar el puntero al borde", oculta: "Solo atajos de teclado" })[Config.ui.bar]; Tabs { options: [{ id: "fija", text: "Fija" }, { id: "auto", text: "Al acercarme" }, { id: "oculta", text: "Oculta" }]; value: Config.ui.bar; onPicked: v => Config.ui.bar = v } }
        Line { title: "Lugar"; on: Config.ui.bar !== "oculta"; Tabs { options: [{ id: "arriba", text: "Arriba" }, { id: "abajo", text: "Abajo" }]; value: Config.ui.barSide; onPicked: v => Config.ui.barSide = v } }
        Range { title: "Opacidad"; on: Config.ui.bar !== "oculta"; hint: value < 0.02 ? "Solo el texto sobre el fondo" : value > 0.98 ? "Un panel sólido" : "Cuánto se oscurece el fondo bajo el panel"; value: Config.ui.barOpacity
            onMoved: v => Config.ui.barOpacity = Math.round(v * 100) / 100 }
    }
    Group {
        title: "Tiempo"
        Line { title: "Mostrar segundos"; hint: "En Ahora; despierta el procesador cada segundo mientras está abierto"; Switch { checked: Config.ui.seconds; onToggled: v => Config.ui.seconds = v } }
        Line { title: "La semana empieza en lunes"; Switch { checked: Config.ui.monday; onToggled: v => Config.ui.monday = v } }
    }
    Group { Line { title: "Volver a los valores de fábrica"; Button { text: "Restablecer"; onClicked: Config.reset("ui") } } }
}
