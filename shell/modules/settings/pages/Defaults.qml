import QtQuick
import qs.core
import qs.services
import qs.design
import qs.components
import qs.modules.settings

// Which application opens what. Read from and written to the same lists every
// other program consults, so a change here is a change everywhere.
Page {
    id: p
    property var roles: []
    property string trouble
    readonly property var hints: ({ web: Lang.t("Enlaces y páginas"), mail: Lang.t("Direcciones de correo"), files: Lang.t("Carpetas y Super + E"), terminal: "Super + Q", text: Lang.t("Notas, código y configuración"),
                                    image: Lang.t("Fotos y dibujos"), video: Lang.t("Películas y grabaciones"), audio: Lang.t("Canciones sueltas"), pdf: Lang.t("Documentos"), archive: Lang.t("ZIP, 7z, RAR y tar") })
    function take(r) { roles = r; trouble = "" }
    Component.onCompleted: Engine.call("apps.roles", {}, take, e => trouble = e)
    Connections { target: Engine; function onOnlineChanged() { if (Engine.online && !p.roles.length) Engine.call("apps.roles", {}, p.take) } }

    component Set: Group {
        id: g
        property var ids: []
        visible: p.roles.length > 0
        Repeater {
            model: g.ids
            Select {
                required property string modelData
                readonly property var r: p.roles.find(x => x.id === modelData) ?? { options: [], others: [], value: "" }
                title: Lang.said(r.text); value: r.value; options: r.options
                hint: !r.options.length ? Lang.t("No hay ninguna instalada") : p.hints[modelData] + (r.others.length ? Lang.t(". Algunos formatos van a ") + r.others.slice(0, 2).join(Lang.t(" y ")) : "")
                onPicked: a => Engine.call("apps.choose", { role: modelData, app: a }, p.take, e => p.trouble = e)
            }
        }
    }
    Group { visible: p.trouble !== ""; Line { title: Lang.t("No se pudo cambiar"); hint: p.trouble } }
    Set { title: Lang.t("Cada día"); ids: ["web", "mail", "files", "terminal"] }
    Set { title: Lang.t("Al abrir un archivo"); ids: ["text", "image", "video", "audio", "pdf", "archive"]; note: Lang.t("Vale para todo el sistema, no solo para NOCTRA. Los formatos que la aplicación elegida no sabe abrir se quedan con la suya.") }
    Group {
        title: Lang.t("Al buscar aplicaciones")
        Line { title: Lang.t("Elegir solo con las flechas"); hint: Lang.t("El ratón y el touchpad no cambian la aplicación elegida ni desplazan la lista"); Switch { checked: Config.launcher.keysOnly; onToggled: v => Config.launcher.keysOnly = v } }
    }
}
