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
    readonly property var hints: ({ web: "Enlaces y páginas", mail: "Direcciones de correo", files: "Carpetas y Super + E", terminal: "Super + Q", text: "Notas, código y configuración",
                                    image: "Fotos y dibujos", video: "Películas y grabaciones", audio: "Canciones sueltas", pdf: "Documentos", archive: "ZIP, 7z, RAR y tar" })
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
                title: r.text ?? ""; value: r.value; options: r.options
                hint: !r.options.length ? "No hay ninguna instalada" : p.hints[modelData] + (r.others.length ? ". Algunos formatos van a " + r.others.slice(0, 2).join(" y ") : "")
                onPicked: a => Engine.call("apps.choose", { role: modelData, app: a }, p.take, e => p.trouble = e)
            }
        }
    }
    Group { visible: p.trouble !== ""; Line { title: "No se pudo cambiar"; hint: p.trouble } }
    Set { title: "Cada día"; ids: ["web", "mail", "files", "terminal"] }
    Set { title: "Al abrir un archivo"; ids: ["text", "image", "video", "audio", "pdf", "archive"]; note: "Vale para todo el sistema, no solo para NOCTRA. Los formatos que la aplicación elegida no sabe abrir se quedan con la suya." }
}
