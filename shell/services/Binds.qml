pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// The shortcuts that are really in force, asked to Hyprland itself.
Singleton {
    id: root
    property var list: []                 // [{ group, text, keys: [..] }]
    readonly property var titles: ({ tuyos: Lang.t("Los tuyos"), abrir: Lang.t("Abrir"), sesion: Lang.t("Sesión y energía"), capturas: Lang.t("Capturas de pantalla"), ventanas: Lang.t("Ventanas"), escritorios: Lang.t("Escritorios"), niveles: Lang.t("Sonido, brillo y música") })
    readonly property var order: ["tuyos", "abrir", "capturas", "ventanas", "escritorios", "sesion", "niveles"]
    readonly property var names: ({ space: Lang.t("Espacio"), return: Lang.t("Intro"), escape: "Esc", comma: ",", period: ".", up: "↑", down: "↓", left: "←", right: "→", tab: "Tab", print: Lang.t("Impr"), "mouse:272": Lang.t("arrastrar"), "mouse:273": Lang.t("arrastrar con el derecho"),
        mouse_down: Lang.t("rueda"), mouse_up: Lang.t("rueda"), xf86audioraisevolume: Lang.t("Volumen +"), xf86audiolowervolume: Lang.t("Volumen −"), xf86audiomute: Lang.t("Silencio"), xf86audiomicmute: Lang.t("Micrófono"), xf86monbrightnessup: Lang.t("Brillo +"), xf86monbrightnessdown: Lang.t("Brillo −"),
        xf86audioplay: Lang.t("Reproducir"), xf86audiopause: Lang.t("Pausa"), xf86audionext: Lang.t("Siguiente"), xf86audioprev: Lang.t("Anterior") })
    function _keys(b) {
        const k = [], m = b.modmask
        if (m & 64) k.push("Super"); if (m & 4) k.push("Ctrl"); if (m & 8) k.push("Alt"); if (m & 1) k.push(Lang.t("Mayús"))
        const n = names[b.key.toLowerCase()] ?? (b.key.length === 1 ? b.key.toUpperCase() : b.key)
        return [...k, n]
    }
    // Hyprland's own binds carry no words. Only those whose key and action leave no doubt are named.
    function _stock(b) {
        const d = (b.dispatcher.match(/\((\w+)\)/) ?? [])[1] ?? b.dispatcher, k = b.key.toLowerCase()
        if (d === "close" || d === "killactive") return ["ventanas", Lang.t("Cerrar la ventana")]
        if (d === "drag") return ["ventanas", Lang.t("Mover la ventana")]
        if (d === "resize") return ["ventanas", Lang.t("Cambiar su tamaño")]
        if (d === "focus" && /^(up|down|left|right)$/.test(k)) return ["ventanas", Lang.t("Ir a la ventana de al lado"), Lang.t("flechas")]
        if (/^[0-9]$/.test(k) && d === "focus") return ["escritorios", Lang.t("Ir a un escritorio"), "1 … 0"]
        if (/^[0-9]$/.test(k) && d === "move") return ["escritorios", Lang.t("Llevar la ventana a un escritorio"), "1 … 0"]
        if (/^mouse_/.test(k) && d === "focus") return ["escritorios", Lang.t("Pasar al siguiente o al anterior"), Lang.t("rueda")]
        if (d === "toggle_special") return ["escritorios", Lang.t("Escritorio aparte")]
        return null
    }
    function refresh() { if (Shell.onHyprland && !ask.running) ask.running = true }
    Component.onCompleted: refresh()
    Connections { target: Lang; function onCodeChanged() { root.refresh() } }
    Process {
        id: ask
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: {
                let l = []
                try { l = JSON.parse(text) } catch (e) { return }
                const out = [], seen = {}
                for (const b of l) {
                    const own = b.description.match(/^NOCTRA\/(\w+): (.*)$/), keys = root._keys(b)
                    let g, t
                    if (own) { g = own[1]; t = Lang.t(own[2]) }
                    else if (b.description) { g = "tuyos"; t = b.description }
                    else { const s = root._stock(b); if (!s) continue; g = s[0]; t = s[1]; if (s[2]) keys[keys.length - 1] = s[2] }
                    const id = g + t, same = seen[id]
                    if (same) { if (!same.some(k => k.join() === keys.join())) same.push(keys); continue }
                    seen[id] = [keys]
                    out.push({ group: g, text: t, ways: seen[id] })
                }
                root.list = out
            }
        }
    }
}
