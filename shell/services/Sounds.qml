pragma Singleton
import QtQuick
import Quickshell
import qs.core

// NOCTRA's own sound set, played through PipeWire. Each category can be muted.
Singleton {
    readonly property var files: ({ mensaje: "mensaje", sistema: "sistema", critico: "critico", medios: "medios", interfaz: "tacto", volumen: "volumen", sesion: "sesion", captura: "captura" })
    readonly property var names: ({ mensaje: Lang.t("Mensajes"), sistema: Lang.t("Sistema"), critico: Lang.t("Críticas"), medios: Lang.t("Multimedia"), interfaz: Lang.t("Interfaz"), volumen: Lang.t("Volumen"), sesion: Lang.t("Sesión"), captura: Lang.t("Capturas de pantalla") })
    property real _last: 0
    function allowed(cat) { return Config.sounds.enabled && Config.sounds.categories[cat] !== false }
    function play(cat, force) {
        const now = Date.now()
        if (!force && (!allowed(cat) || now - _last < 70)) return
        _last = now
        Quickshell.execDetached(["pw-play", "--media-role=Notification", "--volume=" + Config.sounds.volume.toFixed(2), Paths.sounds + "/" + (files[cat] ?? "sistema") + ".wav"])
    }
}
