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
        Line { title: "Abrir la galería"; hint: "Super + W"; Button { text: "Ver fondos"; kind: "solid"; onClicked: Shell.open("wallpapers") } }
        Line { title: "Encaje"; Tabs { options: [{ id: "cubrir", text: "Cubrir" }, { id: "ajustar", text: "Ajustar" }, { id: "centrar", text: "Centrar" }, { id: "mosaico", text: "Mosaico" }]; value: p.c.fit; onPicked: v => Config.wallpaper.fit = v } }
        Line { title: "Transición"; hint: "Al elegir un fondo, la galería se cierra para que la veas"; Tabs { options: [{ id: "luz", text: "Luz" }, { id: "profundidad", text: "Profundidad" }, { id: "disolver", text: "Disolver" }, { id: "azar", text: "Al azar" }]; value: p.c.transition; onPicked: v => Config.wallpaper.transition = v } }
    }
    Group {
        title: "Cambio automático"
        Line { title: "Cambiar solo"; hint: "Los colores del sistema cambian con él"; Switch { checked: p.c.rotate; onToggled: v => Config.wallpaper.rotate = v } }
        Line { title: "Cada"; on: p.c.rotate; Tabs { options: [{ id: 10, text: "10 min" }, { id: 30, text: "30 min" }, { id: 60, text: "1 h" }, { id: 180, text: "3 h" }, { id: 1440, text: "1 día" }]; value: p.c.rotateMinutes; onPicked: v => Config.wallpaper.rotateMinutes = v } }
        Select { title: "Entre"; enabled: p.c.rotate; value: p.c.rotateFrom; options: [{ id: "todos", text: "Toda la biblioteca" }, { id: "favoritos", text: "Favoritos" }, ...(Live.ready ? [{ id: "wallpaper engine", text: "Wallpaper Engine" }] : []), ...Object.keys(p.c.collections).map(k => ({ id: k, text: k }))]; onPicked: v => Config.wallpaper.rotateFrom = v }
    }
    Group {
        title: "Dónde buscar"; note: "Las carpetas se vigilan: lo que añadas aparece solo."
        Repeater { model: p.c.dirs; Line { required property string modelData; title: modelData; hint: { const f = modelData.replace(/^~/, Paths.home), n = Walls.items.filter(i => i.folder.startsWith(f)).length; return n ? n + (n === 1 ? " imagen" : " imágenes") : "Vacía o no existe" } Button { glyph: "trash"; kind: "plain"; onClicked: Config.wallpaper.dirs = p.c.dirs.filter(d => d !== modelData) } } }
        Line { title: "Fondos originales de NOCTRA"; hint: !p.c.hideOwn ? "Aparecen junto a los tuyos" : Walls.items.some(i => Walls.own(i)) ? "Se ocultarán en cuanto haya otro fondo en la biblioteca" : "Ocultos en la galería y en el cambio automático"
            Switch { checked: !p.c.hideOwn; onToggled: v => Config.wallpaper.hideOwn = !v } }
        Line { title: "Añadir carpeta"; Button { text: "Elegir"; glyph: "folder"; onClicked: Shell.pick("folder") } }
    }
    Group {
        title: "Fuente en línea"; note: "Apagada de serie. Al usarla, tus búsquedas viajan a wallhaven.cc; solo se pide contenido apto."
        Line { title: "Wallhaven"; hint: "Añade un estante «En línea» a la galería. Puedes buscar en español"; Switch { checked: p.c.online; onToggled: v => Config.wallpaper.online = v } }
        Line { title: "Búsqueda inicial"; on: p.c.online; Field { width: 280 * Theme.k; text: p.c.onlineQuery; onAccepted: t => Config.wallpaper.onlineQuery = t } }
        Line { title: "Carpeta de descargas"; hint: Paths.pretty(Walls.downloads); on: p.c.online
            Row { spacing: 8 * Theme.k
                Button { visible: p.c.downloads !== ""; text: "La de siempre"; kind: "plain"; onClicked: Config.wallpaper.downloads = "" }
                Button { text: "Elegir"; glyph: "folder"; onClicked: Shell.pick("downloads") } } }
    }
    LiveWalls {}
}
