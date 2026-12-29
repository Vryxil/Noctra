import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var t: Config.theme
    readonly property var pt: Config.pointer
    readonly property bool held: t.locked !== ""
    Group {
        note: p.held ? Lang.t("Mientras uses una paleta guardada, estos ajustes no cambian los colores.") : ""
        Line { title: Lang.t("Aspecto"); on: !p.held; Tabs { options: [{ id: "dark", text: Lang.t("Oscuro") }, { id: "light", text: Lang.t("Claro") }]; value: p.t.mode; onPicked: v => Config.theme.mode = v } }
        Line { title: Lang.t("Carácter"); hint: ({ fiel: Lang.t("Los colores tal como están en el fondo"), vibrante: Lang.t("Más saturación en los acentos"), mineral: Lang.t("Superficies neutras, acento contenido"), mono: Lang.t("Un solo tono en todo el sistema") })[p.t.flavor]; on: !p.held
            Tabs { options: [{ id: "fiel", text: Lang.t("Fiel") }, { id: "vibrante", text: Lang.t("Vibrante") }, { id: "mineral", text: "Mineral" }, { id: "mono", text: "Mono" }]; value: p.t.flavor; onPicked: v => Config.theme.flavor = v } }
        Line { title: Lang.t("Acento"); hint: Lang.t("Automático, uno de los colores del fondo o el que escribas"); on: !p.held
            below: Row {
                spacing: 12 * Theme.k; bottomPadding: 12 * Theme.k
                Button { text: Lang.t("Automático"); active: p.t.accent === ""; onClicked: Config.theme.accent = "" }
                Repeater {
                    model: (Theme.palette.swatches ?? []).slice(0, 7)
                    Item { required property var modelData; width: Theme.control; height: width
                        Rectangle { anchors.centerIn: parent; width: parent.width * (p.t.accent === modelData.color ? 1 : 0.72); height: width; radius: width / 2; color: modelData.color; border.width: 1; border.color: Theme.alpha(Theme.ink, 0.15); Behavior on width { NumberAnimation { duration: Motion.quick } } }
                        Tap { anchors.fill: parent; onClicked: Config.theme.accent = modelData.color } }
                }
                Field { width: 150 * Theme.k; placeholder: "#a3c4ff"; text: p.t.accent; onAccepted: v => { if (/^#?[0-9a-f]{6}$/i.test(v)) Config.theme.accent = (v[0] === "#" ? v : "#" + v).toLowerCase() } }
            } }
        Line { title: Lang.t("Contraste reforzado"); hint: Lang.t("Textos a 7:1 o más sobre cualquier superficie"); on: !p.held; Switch { checked: p.t.highContrast; onToggled: v => Config.theme.highContrast = v } }
    }
    Group {
        title: Lang.t("Paletas guardadas")
        Line { title: Lang.t("Seguir al fondo de pantalla"); hint: Lang.t("Cada fondo trae la suya"); Switch { checked: !p.held; enabled: p.held; onToggled: Config.theme.locked = "" } }
        Repeater {
            model: Object.keys(p.t.saved)
            Line { id: sv; required property string modelData; readonly property var tk: p.t.saved[modelData].tokens; title: modelData
                Row { anchors.verticalCenter: parent.verticalCenter; spacing: -8 * Theme.k; Repeater { model: [sv.tk.accent, sv.tk.second, sv.tk.third, sv.tk.overlay]; Rectangle { required property var modelData; width: 28 * Theme.k; height: width; radius: width / 2; color: modelData } } }
                Button { glyph: "trash"; kind: "plain"; onClicked: Walls.forgetPalette(sv.modelData) }
                Button { text: p.t.locked === sv.modelData ? Lang.t("En uso") : Lang.t("Usar"); active: p.t.locked === sv.modelData; onClicked: Config.theme.locked = p.t.locked === sv.modelData ? "" : sv.modelData } }
        }
        Line { title: Lang.t("Guardar la actual"); Field { id: nm; width: 220 * Theme.k; placeholder: Lang.t("Ponle nombre"); onAccepted: v => { if (v.trim()) { Walls.savePalette(v.trim()); text = "" } } } Button { text: Lang.t("Guardar"); enabled: nm.text.trim() !== ""; onClicked: nm.accepted(nm.text) } }
    }
    Group {
        title: Lang.t("Hasta dónde llega"); note: Walls.error ? Lang.t("La última generación falló: ") + Walls.error : (Theme.palette.problems ?? []).map(x => x.split(": ").map(Lang.said).join(": ").replace(" no existe o no es escribible", Lang.t(" no existe o no es escribible"))).join("\n")
        Repeater {
            model: [{ id: "kitty", t: "Kitty", h: Lang.t("Colores, cursor, selección y pestañas") }, { id: "dolphin", t: "Dolphin", h: Lang.t("Esquema de color y carpetas del mismo tono") }, { id: "gtk", t: Lang.t("Diálogos de archivos"), h: Lang.t("Los de GTK que no usan el selector de NOCTRA") }, { id: "hyprland", t: "Hyprland", h: Lang.t("Bordes y sombras de las ventanas") }, { id: "sddm", t: Lang.t("Inicio de sesión"), h: Lang.t("Fondo y colores de la pantalla de acceso") }]
            Line { required property var modelData; title: modelData.t; hint: modelData.h; Switch { checked: p.t.targets.includes(modelData.id); onToggled: v => Config.theme.targets = v ? [...p.t.targets, modelData.id] : p.t.targets.filter(x => x !== modelData.id) } }
        }
        Range { title: Lang.t("Opacidad de Kitty"); on: p.t.targets.includes("kitty"); value: p.t.kittyOpacity; from: 0.5; to: 1; onReleased: v => Config.theme.kittyOpacity = Math.round(v * 100) / 100; onMoved: v => {} }
    }
    Group {
        title: Lang.t("Puntero"); note: p.pt.on ? Lang.t("Las aplicaciones que ya estaban abiertas pueden seguir con el anterior hasta que las reinicies.") : ""
        Line { title: Lang.t("Puntero de NOCTRA"); hint: Lang.t("Dibujado con la paleta. Apagado, vuelve el que tenías"); Switch { checked: p.pt.on; onToggled: v => Config.pointer.on = v } }
        Line { title: Lang.t("Tamaño del puntero"); on: p.pt.on; Tabs { options: [{ id: 24, text: Lang.t("Normal") }, { id: 32, text: Lang.t("Grande") }, { id: 48, text: Lang.t("Muy grande") }]; value: p.pt.size; onPicked: v => Config.pointer.size = v } }
    }
    aside: [
        // The palette explained by using it.
        Pane {
            width: parent.width; height: 430 * Theme.k; radius: Theme.rLarge; glow: 0.2
            Orb { width: 210 * Theme.k; height: width; x: parent.width - width - 12 * Theme.k; y: 14 * Theme.k; angle: 40; unrest: 0.05 }
            Column {
                x: 26 * Theme.k; width: parent.width - 52 * Theme.k; anchors { bottom: parent.bottom; bottomMargin: 26 * Theme.k } spacing: 10 * Theme.k
                Txt { text: Lang.t("Así se lee"); size: Type.head }
                Txt { text: Lang.t("Texto principal sobre la superficie."); width: parent.width }
                Txt { text: Lang.t("Texto secundario, un paso atrás."); tone: 1; width: parent.width }
                Txt { text: Lang.t("Detalle discreto."); tone: 2; size: Type.caption }
                Row { spacing: 8 * Theme.k; topPadding: 8 * Theme.k
                    Repeater { model: [Theme.accent, Theme.second, Theme.third, Theme.ok, Theme.warn, Theme.crit]; Rectangle { required property var modelData; width: 36 * Theme.k; height: width; radius: width / 2; color: modelData } } }
                Txt { size: Type.caption; tone: 2; width: parent.width; wrapMode: Text.WordWrap
                    text: { const c = Theme.palette.checks ?? []; const l = Array.isArray(c) ? c : Object.values(c); const r = l.map(x => x.ratio).filter(x => x > 0); return r.length ? Lang.t("Contraste comprobado en ") + r.length + Lang.t(" pares. El menor, ") + Math.min(...r).toFixed(1) + ":1." : "" } }
            }
        }
    ]
}
