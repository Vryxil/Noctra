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
        Fact { t: "Equipo"; v: p.m.machine ?? "" }
        Fact { t: "Sistema"; v: p.m.distro ?? "" }
        Fact { t: "Kernel"; v: (p.m.kernel ?? "") + (p.m.zen ? ", linux-zen" : "") }
        Fact { t: "Procesador"; v: p.m.cpu ? p.m.cpu + ", " + p.m.threads + " hilos" : "" }
        Fact { t: "Memoria"; v: Perf.warm ? Perf.gib(Perf.now.mem.total) + " GB" : "" }
        Fact { t: "Hyprland"; v: Hypr.version }
        Fact { t: "Encendido hace"; v: Perf.warm ? Perf.uptime(Perf.now.uptime) : "" }
        Fact { t: "Motor NOCTRA"; v: Engine.online ? "En marcha" : Engine.error }
    }
    Group {
        title: "NOCTRA"
        Line { title: "Diseñado y desarrollado por Vryxil"; hint: (p.version ? "Versión " + p.version + ". " : "") + "Software libre con licencia GPL 3" }
        Line { title: "Código fuente"; hint: "github.com/Vryxil/Noctra"; Button { text: "Abrir en GitHub"; glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/Vryxil/Noctra"]); Shell.close() } } }
    }
    Group {
        title: "Gracias a"
        Line { title: "waywallen y sus complementos, de hypengw"; hint: "Dibujan los fondos animados. Imagen, vídeo y glTF vienen con él. Licencia MIT"
            Button { text: "GitHub"; glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/waywallen/waywallen"]); Shell.close() } } }
        Line { title: "Open Wallpaper Engine, de hypengw"; hint: "El complemento que entiende las escenas y las páginas de Wallpaper Engine. Licencia GPL 2"
            Button { text: "GitHub"; glyph: "link"; onClicked: { Shell.run(["xdg-open", "https://github.com/waywallen/open-wallpaper-engine"]); Shell.close() } } }
    }
    Group {
        title: "Medición"
        Line { title: "Muestreo de Rendimiento"; hint: "Solo mide mientras lo miras"; Tabs { options: [{ id: 500, text: "0,5 s" }, { id: 1000, text: "1 s" }, { id: 2000, text: "2 s" }, { id: 5000, text: "5 s" }]; value: Config.perf.interval; onPicked: v => Config.perf.interval = v } }
    }
    Group {
        title: "Configuración"; note: "Un único archivo: " + Paths.pretty(Paths.config + "/config.json") + ". Puedes editarlo a mano y los cambios se aplican al guardar."
        Line { title: "Abrir la carpeta"; Button { text: "Abrir"; glyph: "folder"; onClicked: { Shell.run(["xdg-open", Paths.config]); Shell.close() } } }
        Line { id: rs; property bool sure: false; title: "Restaurar todo"; hint: sure ? "Se perderán favoritos, colecciones y paletas guardadas" : "Vuelve a la NOCTRA recién instalada"; Timer { running: rs.sure; interval: 5000; onTriggered: rs.sure = false }
            Button { text: rs.sure ? "Sí, restaurar" : "Restaurar"; kind: "danger"; onClicked: { if (!rs.sure) { rs.sure = true; return } rs.sure = false; for (const s of ["ui", "theme", "wallpaper", "sounds", "notifications", "clipboard", "capture", "audio", "light", "perf", "lock", "network", "launcher"]) Config.reset(s) } } }
        Line { title: "Reiniciar la shell"; Button { text: "Reiniciar"; onClicked: Quickshell.reload(true) } }
    }
}
