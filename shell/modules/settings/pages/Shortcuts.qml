import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    property string query: ""
    readonly property string file: Paths.hypr + "/binds.lua"
    function norm(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    function of(g) { const q = norm(query); return Binds.list.filter(b => b.group === g && (!q || norm(b.text + " " + b.ways.map(w => w.join(" ")).join(" ")).includes(q))) }
    Component.onCompleted: Binds.refresh()

    component Combo: Row {
        id: cb
        property var keys: []
        spacing: 6 * Theme.k
        Repeater {
            model: cb.keys
            Rectangle {
                required property string modelData
                width: Math.max(height, kt.implicitWidth + 22 * Theme.k); height: 32 * Theme.k; radius: 10 * Theme.k; color: Theme.washPress
                Txt { id: kt; anchors.centerIn: parent; text: parent.modelData; weight: 560; tone: parent.modelData === "Super" ? 1 : 0 }
            }
        }
    }
    Field { visible: Binds.list.length > 0; width: 360 * Theme.k; glyph: "search"; placeholder: Lang.t("Buscar una acción o una tecla"); onEdited: t => p.query = t }
    Group { visible: !Shell.onHyprland; Line { title: Lang.t("Hyprland no está en marcha"); hint: Lang.t("Los atajos los gestiona el compositor; aquí se leen los que tiene activos.") } }
    Repeater {
        model: Binds.order
        Group {
            id: gr
            required property string modelData
            readonly property var found: p.of(modelData)
            visible: found.length > 0
            title: Binds.titles[modelData]
            Repeater {
                model: gr.found
                Line {
                    id: ln
                    required property var modelData
                    title: modelData.text
                    Row {
                        spacing: 18 * Theme.k; anchors.verticalCenter: parent?.verticalCenter
                        Repeater { model: ln.modelData.ways.slice(0, 2); Combo { required property var modelData; keys: modelData } }
                    }
                }
            }
        }
    }
    Txt { visible: p.query !== "" && Binds.order.every(g => p.of(g).length === 0); text: Lang.t("Ningún atajo coincide"); size: Type.title; tone: 2 }
    Group {
        title: Lang.t("Cambiarlos"); note: Lang.t("Tus atajos van en ") + Paths.pretty(p.file) + Lang.t(" y mandan sobre los de serie. Hyprland los aplica al guardar.")
        Line { title: Lang.t("Editar mis atajos"); Button { text: Lang.t("Abrir el archivo"); onClicked: { Shell.run(["xdg-open", p.file]); Shell.close() } } }
    }
}
