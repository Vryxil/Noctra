import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.wallpaper
    Group {
        Line { title: Lang.t("Abrir la galería"); hint: "Super + W"; Button { text: Lang.t("Ver fondos"); kind: "solid"; onClicked: Shell.open("wallpapers") } }
        Line { title: Lang.t("Encaje"); Tabs { options: [{ id: "cubrir", text: Lang.t("Cubrir") }, { id: "ajustar", text: Lang.t("Ajustar") }, { id: "centrar", text: Lang.t("Centrar") }, { id: "mosaico", text: Lang.t("Mosaico") }]; value: p.c.fit; onPicked: v => Config.wallpaper.fit = v } }
        Line { title: Lang.t("Transición"); hint: Lang.t("Al elegir un fondo, la galería se cierra para que la veas"); Tabs { options: [{ id: "luz", text: Lang.t("Luz") }, { id: "profundidad", text: Lang.t("Profundidad") }, { id: "disolver", text: Lang.t("Disolver") }, { id: "azar", text: Lang.t("Al azar") }]; value: p.c.transition; onPicked: v => Config.wallpaper.transition = v } }
    }
    Group {
        title: Lang.t("Cambio automático")
        Line { title: Lang.t("Cambiar solo"); hint: Lang.t("Los colores del sistema cambian con él"); Switch { checked: p.c.rotate; onToggled: v => Config.wallpaper.rotate = v } }
        Line { title: Lang.t("Cada"); on: p.c.rotate; Tabs { options: [{ id: 10, text: "10 min" }, { id: 30, text: "30 min" }, { id: 60, text: "1 h" }, { id: 180, text: "3 h" }, { id: 1440, text: Lang.t("1 día") }]; value: p.c.rotateMinutes; onPicked: v => Config.wallpaper.rotateMinutes = v } }
        Select { title: Lang.t("Entre"); enabled: p.c.rotate; value: p.c.rotateFrom; options: [{ id: "todos", text: Lang.t("Toda la biblioteca") }, { id: "favoritos", text: Lang.t("Favoritos") }, ...(Live.ready ? [{ id: "wallpaper engine", text: "Wallpaper Engine" }] : []), ...Object.keys(p.c.collections).map(k => ({ id: k, text: k }))]; onPicked: v => Config.wallpaper.rotateFrom = v }
    }
    Group {
        title: Lang.t("Dónde buscar"); note: Lang.t("Las carpetas se vigilan: lo que añadas aparece solo.")
        Repeater { model: p.c.dirs; Line { required property string modelData; title: modelData; hint: { const f = modelData.replace(/^~/, Paths.home), n = Walls.items.filter(i => i.folder.startsWith(f)).length; return n ? n + (n === 1 ? Lang.t(" imagen") : Lang.t(" imágenes")) : Lang.t("Vacía o no existe") } Button { glyph: "trash"; kind: "plain"; onClicked: Config.wallpaper.dirs = p.c.dirs.filter(d => d !== modelData) } } }
        Line { title: Lang.t("Fondos originales de NOCTRA"); hint: !p.c.hideOwn ? Lang.t("Aparecen junto a los tuyos") : Walls.items.some(i => Walls.own(i)) ? Lang.t("Se ocultarán en cuanto haya otro fondo en la biblioteca") : Lang.t("Ocultos en la galería y en el cambio automático")
            Switch { checked: !p.c.hideOwn; onToggled: v => Config.wallpaper.hideOwn = !v } }
        Line { title: Lang.t("Añadir carpeta"); Button { text: Lang.t("Elegir"); glyph: "folder"; onClicked: Shell.pick("folder") } }
    }
    Group {
        title: Lang.t("Fuente en línea"); note: Lang.t("Apagada de serie. Al usarla, tus búsquedas viajan a wallhaven.cc; solo se pide contenido apto.")
        Line { title: "Wallhaven"; hint: Lang.t("Añade un estante «En línea» a la galería. Puedes buscar en español"); Switch { checked: p.c.online; onToggled: v => Config.wallpaper.online = v } }
        Line { title: Lang.t("Búsqueda inicial"); on: p.c.online; Field { width: 280 * Theme.k; text: p.c.onlineQuery; onAccepted: t => Config.wallpaper.onlineQuery = t } }
        Line { title: Lang.t("Carpeta de descargas"); hint: Paths.pretty(Walls.downloads); on: p.c.online
            Row { spacing: 8 * Theme.k
                Button { visible: p.c.downloads !== ""; text: Lang.t("La de siempre"); kind: "plain"; onClicked: Config.wallpaper.downloads = "" }
                Button { text: Lang.t("Elegir"); glyph: "folder"; onClicked: Shell.pick("downloads") } } }
    }
    LiveWalls {}
}
