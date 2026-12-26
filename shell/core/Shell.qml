pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Shared shell state: which module is open, where, and with what intent.
Singleton {
    id: root
    property string active: ""            // module on stage, "" when the desktop is clear
    property string previous: ""
    property string settingsPage: "pantallas"
    property var intent: ({})             // e.g. { page: "audio" } for the settings module
    property string seed: ""              // typed before the search was there to hear it
    signal pick(string kind)              // "images", "folder", "captures" or "downloads", handled on the desktop
    property ShellScreen screen: Quickshell.screens[0] ?? null
    property bool locked: false
    property bool secure: false
    property bool shown: false            // the stage is lit; layers key their entrance on this
    property point pointer: Qt.point(0, 0) // eased, -1..1 from the centre; drives parallax

    readonly property bool onHyprland: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? true : false
    readonly property var modules: ({
        dashboard:     { title: "Ahora",          glyph: "home" },
        launcher:      { title: "Aplicaciones",   glyph: "search" },
        notifications: { title: "Avisos",         glyph: "bell" },
        player:        { title: "Música",         glyph: "music" },
        clipboard:     { title: "Portapapeles",   glyph: "clipboard" },
        wallpapers:    { title: "Fondos",         glyph: "image" },
        performance:   { title: "Rendimiento",    glyph: "activity" },
        power:         { title: "Energía",        glyph: "bolt" },
        settings:      { title: "Ajustes",        glyph: "sliders" }
    })

    // Every page of Ajustes, here so that the application search finds them too.
    readonly property var pages: [
        { id: "pantallas", text: "Pantallas", about: "Resolución, disposición y color de cada monitor.", words: "resolución frecuencia hercios escala escalado orientación girar vrr freesync hdr profundidad color ddc rgb contraste temperatura filtro nocturno brillo monitor" },
        { id: "sonido", text: "Sonido", about: "Por dónde suena, por dónde escucha y cuánto.", words: "volumen micrófono salida entrada auriculares altavoces aplicaciones mezclador silencio balance izquierda derecha" },
        { id: "red", text: "Red", about: "Wi-Fi, cable y DNS.", words: "wifi internet contraseña cable ethernet conexión dns cloudflare google quad9 adguard servidor" },
        { id: "bluetooth", text: "Bluetooth", about: "Dispositivos cercanos y enlazados.", words: "emparejar auriculares ratón teclado dispositivo" },
        { id: "touchpad", text: "Panel táctil", about: "Cómo responde a tus dedos.", words: "touchpad natural tocar clic velocidad aceleración gestos bordes escribir" },
        { id: "color", text: "Color", about: "La paleta sale del fondo de pantalla. Aquí decides cuánto.", words: "tema paleta acento oscuro claro contraste kitty dolphin sddm" },
        { id: "fondos", text: "Fondos", about: "Dónde buscar, cómo encajar y cuándo cambiar.", words: "wallpaper carpeta rotación transición wallhaven encaje originales ocultar animado animados wallpaper engine waywallen steam vídeo descargas" },
        { id: "letra", text: "Letra e iconos", about: "La voz escrita del sistema y el aspecto de tus archivos.", words: "fuente tipografía iconos papirus carpeta tamaño escala interfaz" },
        { id: "movimiento", text: "Movimiento", about: "Profundidad, transparencia y ritmo.", words: "animaciones transparencia efectos cristal 3d reducir ritmo segundos semana lunes" },
        { id: "panel", text: "Panel superior", about: "Cuánto se ve, dónde está y cuándo aparece.", words: "barra opacidad transparencia transparente arriba abajo ocultar automático panel superior reloj" },
        { id: "atajos", text: "Atajos", about: "Todo lo que se abre sin tocar el ratón.", words: "teclado teclas combinaciones super shortcuts recordar" },
        { id: "aplicaciones", text: "Aplicaciones", about: "Con qué se abre cada cosa.", words: "predeterminadas navegador correo archivos terminal editor texto imágenes fotos vídeo música pdf comprimidos abrir con por defecto" },
        { id: "avisos", text: "Avisos", about: "Qué te interrumpe y cómo suena.", words: "notificaciones sonidos no molestar silenciar duración pantalla completa" },
        { id: "portapapeles", text: "Portapapeles", about: "Qué se recuerda, cuánto tiempo y qué nunca.", words: "historial privacidad contraseñas excluir limpiar" },
        { id: "capturas", text: "Capturas", about: "Qué pasa con lo que fotografías de la pantalla.", words: "captura de pantalla screenshot sector ventana completa carpeta puntero imprimir recorte" },
        { id: "energia", text: "Energía y bloqueo", about: "Cuándo descansar y cuándo cerrar la puerta.", words: "bloquear pantalla suspender apagar perfil batería inactividad" },
        { id: "sistema", text: "Sistema", about: "El equipo y la propia NOCTRA.", words: "versión kernel acerca restaurar configuración github autor vryxil" }
    ]

    // An application owns the whole screen. Maximised does not count.
    readonly property bool filled: ToplevelManager.activeToplevel?.fullscreen ?? false

    // Where the user is looking, live; notices and levels follow it.
    readonly property ShellScreen focus_: (onHyprland ? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) : null) ?? Quickshell.screens[0] ?? null

    function focusedScreen() {
        const m = onHyprland ? Hyprland.focusedMonitor : null
        if (m) for (const s of Quickshell.screens) if (s.name === m.name) return s
        return screen && Quickshell.screens.includes(screen) ? screen : Quickshell.screens[0]
    }
    function open(name, params) {
        if (locked || !modules[name]) return
        screen = focusedScreen()
        intent = params || {}
        previous = active
        active = name
    }
    function close() { previous = active; active = "" }
    function toggle(name, params) { active === name ? close() : open(name, params) }
    // Leaving has its own key; with the profiles on screen it turns the page.
    property string powerPage: ""
    function session() { if (active === "power" && powerPage === "sesion") close(); else if (active === "power") turnPower(); else open("power", { page: "sesion" }) }
    signal turnPower()
    function lock() { active = ""; locked = true }

    // Sends a Lua expression to Hyprland (0.55+ speaks Lua only).
    // Programs get back the Qt theme the shell gave up for itself (see bin/noctra).
    readonly property string qtTheme: Quickshell.env("NOCTRA_QT_THEME") || ""
    function run(command, dir) { Quickshell.execDetached({ command: command, workingDirectory: dir || Paths.home, environment: qtTheme ? { QT_QPA_PLATFORMTHEME: qtTheme } : {} }) }
    function launch(entry) {
        const u = Object.assign({}, Config.launcher.uses); u[entry.id] = (u[entry.id] ?? 0) + 1; Config.launcher.uses = u
        run(entry.runInTerminal ? ["kitty", ...entry.command] : entry.command, entry.workingDirectory)
    }
    function hypr(lua) { if (onHyprland) Quickshell.execDetached(["hyprctl", "eval", lua]) }
}
