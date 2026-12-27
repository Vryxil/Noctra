import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.clipboard
    Group {
        note: Clips.available ? "" : Lang.t("El compositor no ofrece acceso al portapapeles (ext-data-control).")
        Line { title: Lang.t("Recordar lo que copio"); Switch { checked: p.c.enabled; onToggled: v => Config.clipboard.enabled = v } }
        Line { title: Lang.t("Incluir imágenes"); on: p.c.enabled; Switch { checked: p.c.images; onToggled: v => Config.clipboard.images = v } }
        Range { title: Lang.t("Cuántas"); on: p.c.enabled; value: p.c.limit; from: 20; to: 400; step: 0.05; show: v => Math.round(v / 10) * 10 + ""; onMoved: v => Config.clipboard.limit = Math.round(v / 10) * 10 }
        Line { title: Lang.t("Olvidar pasadas"); on: p.c.enabled; Tabs { options: [{ id: 1, text: "1 h" }, { id: 8, text: "8 h" }, { id: 24, text: Lang.t("1 día") }, { id: 168, text: Lang.t("1 semana") }, { id: 0, text: Lang.t("Nunca") }]; value: p.c.ttlHours; onPicked: v => Config.clipboard.ttlHours = v } }
    }
    Group {
        title: Lang.t("Privacidad"); note: Lang.t("Por defecto el historial vive solo en memoria y desaparece al cerrar la sesión. Lo fijado se guarda en disco con permisos solo para ti.")
        Line { title: Lang.t("Detectar contraseñas y claves"); hint: Lang.t("Descarta lo que marcan los gestores de contraseñas y lo que parece un secreto: claves, tarjetas, tokens"); Switch { checked: p.c.guard; onToggled: v => Config.clipboard.guard = v } }
        Line { title: Lang.t("Conservar entre sesiones"); hint: Lang.t("Escribe el historial en disco"); Switch { checked: p.c.persist; onToggled: v => Config.clipboard.persist = v } }
        Line { title: Lang.t("Borrar todo ahora"); hint: Clips.items.length + Lang.t(" elementos"); Button { text: Lang.t("Borrar"); kind: "danger"; onClicked: Clips.clear(true) } }
    }
    Group {
        title: Lang.t("Nunca de estas aplicaciones")
        Repeater { model: p.c.exclude; Line { required property string modelData; title: modelData; Button { glyph: "close"; kind: "plain"; onClicked: Config.clipboard.exclude = p.c.exclude.filter(x => x !== modelData) } } }
        Line { title: Lang.t("Añadir"); Field { width: 280 * Theme.k; placeholder: Lang.t("Identificador o parte del nombre"); onAccepted: t => { if (t.trim()) { Config.clipboard.exclude = [...p.c.exclude, t.trim().toLowerCase()]; text = "" } } } }
    }
}
