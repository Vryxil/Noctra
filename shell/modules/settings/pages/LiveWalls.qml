import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

// Wallpaper Engine: one switch that brings everything and, the other way, takes it all out.
Column {
    id: p
    readonly property var c: Config.live
    readonly property bool up: c.on && Live.installed
    readonly property bool bringing: Live.busy === "install" || Live.busy === "update"
    readonly property bool kept: !c.on && Live.installed        // switched off, still on disk
    property bool leaving: false
    width: parent?.width ?? 0; spacing: 26 * Theme.k
    Component.onCompleted: Live.peek()
    function mb(b) { return b >= 1e9 ? Lang.decimal((b / 1e9).toFixed(1)) + " GB" : Math.round(b / 1e6) + " MB" }

    Group {
        title: "Wallpaper Engine"
        note: Lang.t("Apagado de serie. Los mueven waywallen y su complemento Open Wallpaper Engine, dos proyectos libres de hypengw que se descargan de GitHub a su propia carpeta. Los fondos son los de tu Steam: hace falta tener Wallpaper Engine en tu biblioteca.")
        Line {
            title: Lang.t("Fondos animados")
            hint: Live.trouble && !Live.busy && !p.up ? Live.trouble : p.leaving ? Lang.t("¿Borrar también lo descargado? Tus fondos de Steam no se tocan") : Live.busy === "remove" ? Lang.t("Borrando")
                : p.bringing ? ({ app: Lang.t("Descargando waywallen"), plugin: Lang.t("Descargando el complemento"), abrir: Lang.t("Descomprimiendo"), relevo: Lang.t("Comprobando que funciona") })[Live.step] ?? Lang.t("Mirando qué versión toca")
                : p.kept ? Lang.t("Apagado. Lo descargado sigue aquí y ocupa ") + p.mb(Live.size) : !p.up ? Lang.t("Descarga unos 220 MB, ocupa 530 MB y se configura solo") : Live.stage === "failed" ? Live.fault : Live.stage === "playing" ? Lang.t("En marcha") : Live.stage === "starting" ? Lang.t("Arrancando") : Lang.t("Listo. Elige uno en la galería")
            Button { visible: p.up && Live.stage === "failed" && !p.leaving; text: Lang.t("Reintentar"); onClicked: Live.retry() }
            Button { visible: p.up && !p.leaving && !p.bringing; text: Lang.t("Ver fondos"); onClicked: Shell.open("wallpapers", { shelf: "wallpaper engine" }) }
            Button { visible: p.kept && !Live.busy; kind: "plain"; glyph: "trash"; text: Lang.t("Borrar todo"); onClicked: Live.turnOff(true) }
            Switch { anchors.verticalCenter: parent.verticalCenter; visible: !p.bringing && !p.leaving && Live.busy !== "remove"; checked: p.c.on; onToggled: v => { if (v) Live.turnOn(); else if (Live.installed) p.leaving = true; else Live.turnOff(false) } }
            Button { visible: Live.busy === "install"; text: Lang.t("Cancelar"); onClicked: Live.cancel() }
            below: [
                Row { visible: p.leaving; spacing: 10 * Theme.k; bottomPadding: 6 * Theme.k
                    Button { kind: "danger"; glyph: "trash"; text: Lang.t("Borrar todo") + (Live.size ? ", " + p.mb(Live.size) : ""); onClicked: { p.leaving = false; Live.turnOff(true) } }
                    Button { text: Lang.t("Solo apagar"); onClicked: { p.leaving = false; Live.turnOff(false) } }
                    Button { kind: "plain"; text: Lang.t("Cancelar"); onClicked: p.leaving = false } },
                Rectangle { visible: p.bringing; width: parent.width; height: 6 * Theme.k; radius: height / 2; color: Theme.wash
                    Rectangle { width: Math.max(height, parent.width * Live.part); height: parent.height; radius: height / 2; color: Theme.accent; Behavior on width { NumberAnimation { duration: Motion.quick } } } },
                Item { visible: p.bringing; width: 1; height: 4 * Theme.k }
            ]
        }
        Line {
            visible: p.up; title: Lang.t("Tu Steam")
            hint: Live.looking && !Live.steam ? Lang.t("Buscando") : Live.steam === "no" ? Lang.t("No se encuentra Steam en este equipo") : Live.steam === "sin" ? Lang.t("Wallpaper Engine no está instalado en Steam") : Live.steam === "vacio" ? Lang.t("Aún no hay fondos: suscríbete a alguno desde Wallpaper Engine")
                : Live.items.length + (Live.items.length === 1 ? Lang.t(" fondo") : Lang.t(" fondos")) + (Live.other ? Lang.t(", y ") + Live.other + (Live.other === 1 ? Lang.t(" que solo funciona") : Lang.t(" que solo funcionan")) + Lang.t(" en Windows") : "")
            Button { text: Lang.t("Buscar"); glyph: "refresh"; kind: "plain"; onClicked: Live.look() }
            Button { visible: Live.steam !== "bien" || p.c.library !== ""; text: p.c.library ? Lang.t("Quitar carpeta") : Lang.t("Elegir carpeta"); glyph: "folder"; onClicked: p.c.library ? Config.live.library = "" : Shell.pick("steam") }
        }
        Line { visible: p.up; title: Lang.t("Sonido"); hint: Lang.t("Algunos fondos traen música o ruido propio"); Switch { checked: p.c.sound; onToggled: v => Config.live.sound = v } }
        Line { visible: p.up; title: Lang.t("Fluidez"); hint: Lang.t("Más imágenes por segundo, más trabajo para la gráfica. Los vídeos van a la suya"); Tabs { options: [{ id: 15, text: "15" }, { id: 30, text: "30" }, { id: 60, text: "60" }, { id: 120, text: "120" }]; value: p.c.fps; onPicked: v => Config.live.fps = v } }
        Line { visible: p.up && Energy.hasBattery; title: Lang.t("Parar sin el cargador"); hint: Lang.t("A pantalla completa y con la sesión bloqueada paran siempre"); Switch { checked: p.c.battery; onToggled: v => Config.live.battery = v } }
    }
    Group {
        visible: p.up; title: Lang.t("Versiones de Wallpaper Engine")
        Line {
            title: Live.newer ? Lang.t("Hay una versión nueva") : "waywallen " + Live.app + Lang.t(", complemento ") + Live.plugin
            hint: Live.busy === "check" ? Lang.t("Mirando en GitHub") : Live.trouble ? Live.trouble : Live.newer ? Live.news : Live.checked ? Lang.t("Al día. Comprobado ") + Clock.ago(Live.checked * 1000).toLowerCase() : Lang.t("Sin comprobar todavía")
            Button { visible: !p.bringing; enabled: !Live.busy; text: Lang.t("Buscar ahora"); kind: Live.newer ? "plain" : "soft"; onClicked: Live.check(false) }
            Button { visible: Live.newer && !p.bringing; enabled: !Live.busy; kind: "solid"; text: Lang.t("Actualizar"); onClicked: Live.update() }
        }
        Line { title: Lang.t("Comprobación"); hint: p.c.check ? Lang.t("Mira en GitHub cada 2 días") : Lang.t("Solo cuando pulses «Buscar ahora»"); Tabs { options: [{ id: true, text: Lang.t("Automática") }, { id: false, text: Lang.t("Manual") }]; value: p.c.check; onPicked: v => Config.live.check = v } }
        Line { on: p.c.check; title: Lang.t("Instalar solas"); hint: Lang.t("El fondo se queda quieto unos segundos mientras cambia. Si la nueva no funciona, vuelve la anterior"); Switch { checked: p.c.auto; onToggled: v => Config.live.auto = v } }
        Line { on: p.c.check; title: Lang.t("Avisarme"); hint: p.c.auto ? Lang.t("Cuando se haya actualizado") : Lang.t("Cuando haya una versión nueva"); Switch { checked: p.c.notify; onToggled: v => Config.live.notify = v } }
    }
}
