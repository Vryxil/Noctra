import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.capture
    function shoot(what) { Shell.close(); wait.what = what; wait.restart() }
    Timer { id: wait; property string what; interval: Motion.slow + 120; onTriggered: what === "pantalla" ? Shots.snap(what) : Shots.choose(what) }
    Group {
        note: Lang.t("Impr deja elegir entre sector, ventana y pantalla. Con Mayús captura la pantalla al momento; con Alt, la ventana activa. Super + Mayús + C hace lo mismo que Impr.")
        Line { title: Lang.t("Capturar ahora"); Row { spacing: 8 * Theme.k; Repeater { model: Shots.modes; Button { required property var modelData; text: modelData.text; onClicked: p.shoot(modelData.id) } } } }
    }
    Group {
        title: Lang.t("Qué hacer con ella")
        Line { title: Lang.t("Copiar al portapapeles"); hint: Lang.t("Lista para pegar"); Switch { checked: p.c.copy; onToggled: v => { Config.capture.copy = v; if (!v) Config.capture.save = true } } }
        Line { title: Lang.t("Guardar como archivo"); hint: Lang.t("PNG, sin pérdida"); Switch { checked: p.c.save; onToggled: v => { Config.capture.save = v; if (!v) Config.capture.copy = true } } }
        Line { title: Lang.t("Carpeta"); hint: Paths.pretty(Shots.folder); on: p.c.save
            Row { spacing: 8 * Theme.k
                Button { visible: p.c.folder !== ""; text: Lang.t("La de siempre"); kind: "plain"; onClicked: Config.capture.folder = "" }
                Button { text: Lang.t("Elegir"); glyph: "folder"; onClicked: Shell.pick("captures") } } }
        Line { title: Lang.t("Incluir el puntero"); Switch { checked: p.c.pointer; onToggled: v => Config.capture.pointer = v } }
    }
}
