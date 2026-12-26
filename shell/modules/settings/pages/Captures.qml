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
        note: "Impr captura la pantalla; con Alt, la ventana activa; con Mayús, el sector que dibujes. Super + Mayús + C deja elegir."
        Line { title: "Capturar ahora"; Row { spacing: 8 * Theme.k; Repeater { model: Shots.modes; Button { required property var modelData; text: modelData.text; onClicked: p.shoot(modelData.id) } } } }
    }
    Group {
        title: "Qué hacer con ella"
        Line { title: "Copiar al portapapeles"; hint: "Lista para pegar"; Switch { checked: p.c.copy; onToggled: v => { Config.capture.copy = v; if (!v) Config.capture.save = true } } }
        Line { title: "Guardar como archivo"; hint: "PNG, sin pérdida"; Switch { checked: p.c.save; onToggled: v => { Config.capture.save = v; if (!v) Config.capture.copy = true } } }
        Line { title: "Carpeta"; hint: Paths.pretty(Shots.folder); on: p.c.save
            Row { spacing: 8 * Theme.k
                Button { visible: p.c.folder !== ""; text: "La de siempre"; kind: "plain"; onClicked: Config.capture.folder = "" }
                Button { text: "Elegir"; glyph: "folder"; onClicked: Shell.pick("captures") } } }
        Line { title: "Incluir el puntero"; Switch { checked: p.c.pointer; onToggled: v => Config.capture.pointer = v } }
    }
}
