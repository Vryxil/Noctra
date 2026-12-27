import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var g: Config.input.touchpad.gestures ?? ({})
    Group { visible: Engine.touchpads.length === 0; Line { title: Lang.t("No se detecta ningún panel táctil"); hint: Lang.t("Cuando conectes uno aparecerán aquí solo los ajustes que admita.") } }
    Repeater {
        model: Engine.touchpads
        Column {
            id: t
            required property var modelData
            readonly property string h: modelData.hypr
            readonly property var c: Config.input.touchpad[h] ?? ({})
            function set(k, v) { Hypr.touch(h, k, v) }
            width: parent.width; spacing: 30 * Theme.k
            Group {
                title: t.modelData.name
                Line { title: Lang.t("Activo"); Switch { checked: t.c.enabled ?? true; onToggled: v => t.set("enabled", v) } }
                Line { title: Lang.t("Desplazamiento natural"); hint: Lang.t("El contenido sigue a los dedos"); Switch { checked: t.c.natural_scroll ?? false; onToggled: v => t.set("natural_scroll", v) } }
                Line { title: Lang.t("Desplazar con"); hint: Lang.t("Ofrecido según los dedos que distingue el panel")
                    Tabs { options: [...(t.modelData.fingers >= 2 ? [{ id: "2fg", text: Lang.t("Dos dedos") }] : []), { id: "edge", text: Lang.t("El borde") }, { id: "no_scroll", text: Lang.t("Nada") }]; value: t.c.scroll_method ?? (t.modelData.fingers >= 2 ? "2fg" : "edge"); onPicked: v => t.set("scroll_method", v) } }
                Range { title: Lang.t("Cantidad de desplazamiento"); value: t.c.scroll_factor ?? 1; from: 0.2; to: 3; show: v => v.toFixed(1) + "×"; onMoved: v => t.set("scroll_factor", Math.round(v * 10) / 10) }
            }
            Group {
                Line { title: Lang.t("Tocar para hacer clic"); Switch { checked: t.c.tap_to_click ?? true; onToggled: v => t.set("tap_to_click", v) } }
                Line { title: Lang.t("Tocar y arrastrar"); on: t.c.tap_to_click ?? true; Switch { checked: t.c.tap_and_drag ?? true; onToggled: v => t.set("tap_and_drag", v) } }
                Line { visible: t.modelData.clickpad && t.modelData.fingers >= 2; title: Lang.t("Clic derecho con dos dedos"); hint: Lang.t("En lugar de pulsar la esquina inferior derecha"); Switch { checked: t.c.clickfinger_behavior ?? false; onToggled: v => t.set("clickfinger_behavior", v) } }
                Line { title: Lang.t("Ignorar mientras escribo"); Switch { checked: t.c.disable_while_typing ?? true; onToggled: v => t.set("disable_while_typing", v) } }
            }
            Group {
                Range { title: Lang.t("Velocidad del puntero"); value: t.c.sensitivity ?? 0; from: -1; to: 1; show: v => (v > 0 ? "+" : "") + v.toFixed(2); onMoved: v => t.set("sensitivity", Math.round(v * 20) / 20) }
                Line { title: Lang.t("Aceleración"); Tabs { options: [{ id: "adaptive", text: Lang.t("Adaptativa") }, { id: "flat", text: Lang.t("Constante") }]; value: t.c.accel_profile ?? "adaptive"; onPicked: v => t.set("accel_profile", v) } }
            }
        }
    }
    Group {
        visible: Engine.touchpads.some(t => t.fingers >= 3)
        title: Lang.t("Gestos"); note: Lang.t("Cambiar un gesto recarga la configuración de Hyprland.")
        Line { title: Lang.t("Cambiar de espacio deslizando"); Switch { checked: p.g.workspaces ?? false; onToggled: v => Hypr.gesture("workspaces", v) } }
        Line { title: Lang.t("Abrir Ahora deslizando hacia arriba"); Switch { checked: p.g.dashboard ?? false; onToggled: v => Hypr.gesture("dashboard", v) } }
        Line { title: Lang.t("Dedos"); Tabs { options: [{ id: 3, text: Lang.t("Tres") }, ...(Engine.touchpads.some(t => t.fingers >= 4) ? [{ id: 4, text: Lang.t("Cuatro") }] : [])]; value: p.g.fingers ?? 3; onPicked: v => Hypr.gesture("fingers", v) } }
    }
    Group { visible: Object.keys(Config.input.touchpad).length > 0; Line { title: Lang.t("Volver a los valores de fábrica"); hint: Lang.t("Retira todo lo que NOCTRA ha cambiado en tus paneles"); Button { text: Lang.t("Restablecer"); onClicked: { Config.input.touchpad = ({}); Hypr.save(); Quickshell.execDetached(["hyprctl", "reload", "config-only"]) } } } }
}
