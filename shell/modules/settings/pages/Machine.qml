import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var m: Engine.machine
    readonly property string version: vf.text().trim()
    FileView { id: vf; path: Paths.root + "/VERSION"; blockLoading: true; printErrors: false }
    Component.onCompleted: Perf.light++
    Component.onDestruction: Perf.light--
    Column {
        width: parent.width; spacing: 18 * Theme.k
        component Fact: Row { property string t; property string v; visible: v !== ""; spacing: 20 * Theme.k; Txt { text: parent.t; tone: 2; width: 170 * Theme.k; size: Type.lead } Txt { text: parent.v; size: Type.lead; weight: 520; width: Math.min(implicitWidth, 560 * Theme.k) } }
        Fact { t: Lang.t("Equipo"); v: p.m.machine ?? "" }
        Fact { t: Lang.t("Sistema"); v: p.m.distro ?? "" }
        Fact { t: "Kernel"; v: (p.m.kernel ?? "") + (p.m.zen ? ", linux-zen" : "") }
        Fact { t: Lang.t("Procesador"); v: p.m.cpu ? p.m.cpu + ", " + p.m.threads + Lang.t(" hilos") : "" }
        Fact { t: Lang.t("Memoria"); v: Perf.warm ? Perf.gib(Perf.now.mem.total) + " GB" : "" }
        Fact { t: "Hyprland"; v: Hypr.version }
        Fact { t: Lang.t("Encendido hace"); v: Perf.warm ? Perf.uptime(Perf.now.uptime) : "" }
        Fact { t: Lang.t("Motor NOCTRA"); v: Engine.online ? Lang.t("En marcha") : Engine.error }
    }
    Group {
        title: "NOCTRA"
        Line { title: Lang.t("Diseñado y desarrollado por Vryxil"); hint: (p.version ? Lang.t("Versión ") + p.version + ". " : "") + Lang.t("Software libre con licencia GPL 3") }
        Line { title: Lang.t("Código fuente"); hint: "github.com/Vryxil/Noctra"; Button { text: Lang.t("Abrir en GitHub"); glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/Vryxil/Noctra"]); Shell.close() } } }
    }
    Group {
        title: Lang.t("Gracias a")
        Line { title: Lang.t("waywallen y sus complementos, de hypengw"); hint: Lang.t("Dibujan los fondos animados. Imagen, vídeo y glTF vienen con él. Licencia MIT")
            Button { text: "GitHub"; glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/waywallen/waywallen"]); Shell.close() } } }
        Line { title: Lang.t("Open Wallpaper Engine, de hypengw"); hint: Lang.t("El complemento que entiende las escenas y las páginas de Wallpaper Engine. Licencia GPL 2")
            Button { text: "GitHub"; glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/waywallen/open-wallpaper-engine"]); Shell.close() } } }
    }
    Group {
        title: Lang.t("Medición")
        Line { title: Lang.t("Muestreo de Rendimiento"); hint: Lang.t("Solo mide mientras lo miras"); Tabs { options: [{ id: 500, text: Lang.t("0,5 s") }, { id: 1000, text: "1 s" }, { id: 2000, text: "2 s" }, { id: 5000, text: "5 s" }]; value: Config.perf.interval; onPicked: v => Config.perf.interval = v } }
    }
    Group {
        title: Lang.t("Configuración"); note: Lang.t("Un único archivo: ") + Paths.pretty(Paths.config + "/config.json") + Lang.t(". Puedes editarlo a mano y los cambios se aplican al guardar.")
        Line { title: Lang.t("Abrir la carpeta"); Button { text: Lang.t("Abrir"); glyph: "folder"; onClicked: { Shell.run(["xdg-open", Paths.config]); Shell.close() } } }
        Line { id: rs; property bool sure: false; title: Lang.t("Restaurar todo"); hint: sure ? Lang.t("Se perderán favoritos, colecciones y paletas guardadas") : Lang.t("Vuelve a la NOCTRA recién instalada"); Timer { running: rs.sure; interval: 5000; onTriggered: rs.sure = false }
            Button { text: rs.sure ? Lang.t("Sí, restaurar") : Lang.t("Restaurar"); kind: "danger"; onClicked: { if (!rs.sure) { rs.sure = true; return } rs.sure = false; for (const s of ["ui", "theme", "wallpaper", "sounds", "notifications", "clipboard", "capture", "audio", "light", "perf", "lock", "network", "bluetooth", "launcher"]) Config.reset(s); Config.reset("pointer", ["on", "size"]) } } }
        Line { title: Lang.t("Reiniciar la shell"); Button { text: Lang.t("Reiniciar"); onClicked: Quickshell.reload(true) } }
    }
}
