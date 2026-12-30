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
    property bool sharing: false          // choosing what an application may see
    property bool signing: false          // the administrator's password is being asked for
    readonly property bool asked: sharing || signing      // a question stands over everything and has the keyboard
    property bool keeper: false           // that password is ours to ask for
    property bool shown: false            // the stage is lit; layers key their entrance on this
    property point pointer: Qt.point(0, 0) // eased, -1..1 from the centre; drives parallax

    readonly property bool onHyprland: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? true : false
    readonly property var modules: ({
        dashboard:     { title: Lang.t("Ahora"),          glyph: "home" },
        launcher:      { title: Lang.t("Aplicaciones"),   glyph: "search" },
        notifications: { title: Lang.t("Avisos"),         glyph: "bell" },
        player:        { title: Lang.t("Música"),         glyph: "music" },
        clipboard:     { title: Lang.t("Portapapeles"),   glyph: "clipboard" },
        wallpapers:    { title: Lang.t("Fondos"),         glyph: "image" },
        performance:   { title: Lang.t("Rendimiento"),    glyph: "activity" },
        power:         { title: Lang.t("Energía"),        glyph: "bolt" },
        settings:      { title: Lang.t("Ajustes"),        glyph: "sliders" }
    })

    // Every page of Ajustes, here so that the application search finds them too.
    readonly property var pages: [
        { id: "pantallas", text: Lang.t("Pantallas"), about: Lang.t("Resolución, disposición y color de cada monitor."), words: Lang.t("resolución frecuencia hercios escala escalado orientación girar vrr freesync hdr profundidad color ddc rgb contraste temperatura filtro nocturno brillo monitor") },
        { id: "sonido", text: Lang.t("Sonido"), about: Lang.t("Por dónde suena, por dónde escucha y cuánto."), words: Lang.t("volumen micrófono salida entrada auriculares altavoces aplicaciones mezclador silencio balance izquierda derecha") },
        { id: "red", text: Lang.t("Red"), about: Lang.t("Wi-Fi, cable y DNS."), words: Lang.t("wifi internet contraseña cable ethernet conexión dns cloudflare google quad9 adguard servidor") },
        { id: "bluetooth", text: "Bluetooth", about: Lang.t("Dispositivos cercanos y enlazados."), words: Lang.t("emparejar auriculares ratón teclado dispositivo") },
        { id: "touchpad", text: Lang.t("Panel táctil"), about: Lang.t("Cómo responde a tus dedos."), words: Lang.t("touchpad natural tocar clic velocidad aceleración gestos bordes escribir") },
        { id: "color", text: "Color", about: Lang.t("La paleta sale del fondo de pantalla. Aquí decides cuánto."), words: Lang.t("tema paleta acento oscuro claro contraste kitty dolphin sddm puntero cursor ratón tamaño") },
        { id: "fondos", text: Lang.t("Fondos"), about: Lang.t("Dónde buscar, cómo encajar y cuándo cambiar."), words: Lang.t("wallpaper carpeta rotación transición wallhaven encaje originales ocultar animado animados wallpaper engine waywallen steam vídeo descargas toplist últimos") },
        { id: "letra", text: Lang.t("Letra e iconos"), about: Lang.t("La voz escrita del sistema y el aspecto de tus archivos."), words: Lang.t("fuente tipografía iconos papirus carpeta tamaño escala interfaz") },
        { id: "movimiento", text: Lang.t("Movimiento"), about: Lang.t("Profundidad, transparencia y ritmo."), words: Lang.t("animaciones transparencia efectos cristal 3d reducir ritmo segundos semana lunes") },
        { id: "panel", text: Lang.t("Panel superior"), about: Lang.t("Cuánto se ve, dónde está y cuándo aparece."), words: Lang.t("barra opacidad transparencia transparente arriba abajo ocultar automático panel superior reloj flotante cristal estilo franja") },
        { id: "clima", text: Lang.t("Clima"), about: Lang.t("El cielo de tu ciudad en el panel principal."), words: Lang.t("tiempo meteorología temperatura lluvia ciudad ubicación pronóstico previsión grados viento sol") },
        { id: "atajos", text: Lang.t("Atajos"), about: Lang.t("Todo lo que se abre sin tocar el ratón."), words: Lang.t("teclado teclas combinaciones super shortcuts recordar") },
        { id: "aplicaciones", text: Lang.t("Aplicaciones"), about: Lang.t("Con qué se abre cada cosa."), words: Lang.t("predeterminadas navegador correo archivos terminal editor texto imágenes fotos vídeo música pdf comprimidos abrir con por defecto lanzador buscador flechas teclado ratón touchpad") },
        { id: "avisos", text: Lang.t("Avisos"), about: Lang.t("Qué te interrumpe y cómo suena."), words: Lang.t("notificaciones sonidos no molestar silenciar duración pantalla completa") },
        { id: "portapapeles", text: Lang.t("Portapapeles"), about: Lang.t("Qué se recuerda, cuánto tiempo y qué nunca."), words: Lang.t("historial privacidad contraseñas excluir limpiar") },
        { id: "capturas", text: Lang.t("Capturas"), about: Lang.t("Qué pasa con lo que fotografías de la pantalla."), words: Lang.t("captura de pantalla screenshot sector ventana completa carpeta puntero imprimir recorte") },
        { id: "energia", text: Lang.t("Energía y bloqueo"), about: Lang.t("Cuándo descansar y cuándo cerrar la puerta."), words: Lang.t("bloquear pantalla suspender apagar perfil batería inactividad administrador contraseña permiso sudo polkit") },
        { id: "idioma", text: Lang.t("Idioma"), about: Lang.t("En qué te habla NOCTRA."), words: Lang.t("idioma language español inglés english spanish traducción lengua") },
        { id: "sistema", text: Lang.t("Sistema"), about: Lang.t("El equipo y la propia NOCTRA."), words: Lang.t("versión kernel acerca restaurar configuración github autor vryxil") }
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
        if (locked || asked || !modules[name]) return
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
    function run(command, dir, env) { Quickshell.execDetached({ command: command, workingDirectory: dir || Paths.home, environment: Object.assign(qtTheme ? { QT_QPA_PLATFORMTHEME: qtTheme } : {}, env) }) }
    // Telegram and its forks take the system colour from Qt, and Qt only asks GTK,
    // where NOCTRA leaves it, on desktops of that family. Elsewhere it is always blue.
    function accentEnv(id) {
        const d = Quickshell.env("XDG_CURRENT_DESKTOP") || "Hyprland"
        return /telegram|ayugram|64gram|materialgram|forkgram/i.test(id) && !/gnome/i.test(d) ? { XDG_CURRENT_DESKTOP: d + ":GNOME" } : {}
    }
    function launch(entry) {
        const u = Object.assign({}, Config.launcher.uses); u[entry.id] = (u[entry.id] ?? 0) + 1; Config.launcher.uses = u
        run(entry.runInTerminal ? ["kitty", ...entry.command] : entry.command, entry.workingDirectory, accentEnv(entry.id))
    }
    function hypr(lua) { if (onHyprland) Quickshell.execDetached(["hyprctl", "eval", lua]) }
}
