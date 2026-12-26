pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// The shortcuts that are really in force, asked to Hyprland itself.
Singleton {
    id: root
    property var list: []                 // [{ group, text, keys: [..] }]
    readonly property var titles: ({ tuyos: "Los tuyos", abrir: "Abrir", sesion: "Sesión y energía", capturas: "Capturas de pantalla", ventanas: "Ventanas", escritorios: "Escritorios", niveles: "Sonido, brillo y música" })
    readonly property var order: ["tuyos", "abrir", "capturas", "ventanas", "escritorios", "sesion", "niveles"]
    readonly property var names: ({ space: "Espacio", return: "Intro", escape: "Esc", comma: ",", period: ".", up: "↑", down: "↓", left: "←", right: "→", tab: "Tab", print: "Impr", "mouse:272": "arrastrar", "mouse:273": "arrastrar con el derecho",
        mouse_down: "rueda", mouse_up: "rueda", xf86audioraisevolume: "Volumen +", xf86audiolowervolume: "Volumen −", xf86audiomute: "Silencio", xf86audiomicmute: "Micrófono", xf86monbrightnessup: "Brillo +", xf86monbrightnessdown: "Brillo −",
        xf86audioplay: "Reproducir", xf86audiopause: "Pausa", xf86audionext: "Siguiente", xf86audioprev: "Anterior" })
    function _keys(b) {
        const k = [], m = b.modmask
        if (m & 64) k.push("Super"); if (m & 4) k.push("Ctrl"); if (m & 8) k.push("Alt"); if (m & 1) k.push("Mayús")
        const n = names[b.key.toLowerCase()] ?? (b.key.length === 1 ? b.key.toUpperCase() : b.key)
        return [...k, n]
    }
    // Hyprland's own binds carry no words. Only those whose key and action leave no doubt are named.
    function _stock(b) {
        const d = (b.dispatcher.match(/\((\w+)\)/) ?? [])[1] ?? b.dispatcher, k = b.key.toLowerCase()
        if (d === "close" || d === "killactive") return ["ventanas", "Cerrar la ventana"]
        if (d === "drag") return ["ventanas", "Mover la ventana"]
        if (d === "resize") return ["ventanas", "Cambiar su tamaño"]
        if (d === "focus" && /^(up|down|left|right)$/.test(k)) return ["ventanas", "Ir a la ventana de al lado", "flechas"]
        if (/^[0-9]$/.test(k) && d === "focus") return ["escritorios", "Ir a un escritorio", "1 … 0"]
        if (/^[0-9]$/.test(k) && d === "move") return ["escritorios", "Llevar la ventana a un escritorio", "1 … 0"]
        if (/^mouse_/.test(k) && d === "focus") return ["escritorios", "Pasar al siguiente o al anterior", "rueda"]
        if (d === "toggle_special") return ["escritorios", "Escritorio aparte"]
        return null
    }
    function refresh() { if (Shell.onHyprland && !ask.running) ask.running = true }
    Component.onCompleted: refresh()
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
                    if (own) { g = own[1]; t = own[2] }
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
