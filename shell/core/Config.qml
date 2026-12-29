pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Every persistent preference, in one human-editable JSON file. Editing the
// file by hand is live too: changes flow both ways.
Singleton {
    id: root
    readonly property alias ui: data.ui
    readonly property alias locale: data.locale
    readonly property alias theme: data.theme
    readonly property alias wallpaper: data.wallpaper
    readonly property alias live: data.live
    readonly property alias files: data.files
    readonly property alias sounds: data.sounds
    readonly property alias notifications: data.notifications
    readonly property alias clipboard: data.clipboard
    readonly property alias capture: data.capture
    readonly property alias audio: data.audio
    readonly property alias light: data.light
    readonly property alias perf: data.perf
    readonly property alias lock: data.lock
    readonly property alias input: data.input
    readonly property alias displays: data.displays
    readonly property alias quick: data.quick
    readonly property alias network: data.network
    readonly property alias bluetooth: data.bluetooth
    readonly property alias launcher: data.launcher
    readonly property alias pointer: data.pointer
    readonly property alias weather: data.weather
    property bool ready: false
    property bool fresh: false            // there was no file: NOCTRA's first time here
    signal loaded()

    function save() { write.restart() }

    Timer { id: write; interval: 250; onTriggered: file.writeAdapter() }

    FileView {
        id: file
        path: Paths.config + "/config.json"
        watchChanges: true
        printErrors: false
        blockLoading: true
        atomicWrites: true
        onFileChanged: reload()
        onAdapterUpdated: if (root.ready) write.restart()
        onLoaded: { root.ready = true; root.loaded() }
        onLoadFailed: err => {
            root.ready = true
            if (err === FileViewError.FileNotFound) { root.fresh = true; write.restart() }
            root.loaded()
        }

        Prefs { id: data }
    }
    Prefs { id: factory }

    // Puts one section (or some of its keys) back to how it shipped.
    function reset(section, only) {
        const from = factory[section], to = data[section]
        for (const k in from) if (k !== "objectName" && typeof from[k] !== "function" && (!only || only.includes(k))) to[k] = from[k]
    }

    component Prefs: JsonAdapter {
        property JsonObject locale: JsonObject {
            property string language: "auto"         // auto | es | en
        }
        property JsonObject ui: JsonObject {
            property real scale: 1.0
            property string effects: "completo"      // completo | equilibrado | reducido
            property real motion: 1.0                // multiplies every duration; 0 disables movement
            property real density: 0.62              // how much a pane hides what is behind it
            property string bar: "fija"              // fija | auto | oculta
            property string barStyle: "flotante"     // flotante | franja
            property string barSide: "arriba"        // arriba | abajo
            property real barOpacity: 0.4            // of the strip: 0 clear, 1 solid
            property real barGlass: 0.5              // of the floating sheet, likewise
            property string fontText: "Mona Sans"
            property string fontMono: "Monaspace Neon Var"
            property bool seconds: false
            property bool monday: true
        }
        property JsonObject theme: JsonObject {
            property string mode: "dark"
            property string flavor: "fiel"
            property string accent: ""
            property bool highContrast: false
            property string locked: ""               // name of a saved palette, "" follows the wallpaper
            property var saved: ({})
            property list<string> targets: ["kitty", "dolphin", "hyprland", "sddm", "gtk"]
            property string icons: "Papirus-Dark"
            property real kittyOpacity: 0.90
        }
        property JsonObject wallpaper: JsonObject {
            property string current: ""
            property var perMonitor: ({})            // name -> { path, fit, x, y }
            property string fit: "cubrir"            // cubrir | ajustar | centrar | mosaico
            property list<string> dirs: ["~/Pictures/Wallpapers", "~/Imágenes/Wallpapers"]
            property list<string> favorites: []
            property var collections: ({})
            property string transition: "luz"        // luz | profundidad | disolver | azar
            property bool rotate: false
            property int rotateMinutes: 30
            property string rotateFrom: "todos"      // todos | favoritos | nombre de colección
            property bool hideOwn: false             // leave NOCTRA's originals out of the library
            property bool online: false
            property string onlineQuery: "minimal architecture"
            property string onlineKind: "111"        // general, anime and people, as Wallhaven writes it
            property string onlineOrder: "relevance" // relevance | date_added | toplist | hot | random
            property string onlineRange: "1M"        // how far back the toplist looks: 1d | 1w | 1M | 6M | 1y
            property string downloads: ""            // "" = the first folder of the library
        }
        property JsonObject live: JsonObject {       // Wallpaper Engine, drawn by waywallen
            property bool on: false
            property var set: ({})                   // screen, or "" for all -> { dir, name, kind }, or false for a still one
            property string before: ""               // the wallpaper to go back to
            property bool sound: false
            property int fps: 30
            property bool battery: true              // rest while unplugged
            property string library: ""              // a Steam library it did not find by itself
            property bool check: true                // look for new versions every two days
            property bool auto: false                // and install them without asking
            property bool notify: true
        }
        property JsonObject files: JsonObject {
            property string view: "mosaico"          // mosaico | lista
            property string sort: "fecha"            // fecha | nombre | tamaño
            property bool hidden: false
            property string last: ""                 // last folder used, for apps that suggest none
        }
        property JsonObject sounds: JsonObject {
            property bool enabled: true
            property real volume: 0.7
            property var categories: ({ mensaje: true, sistema: true, critico: true, medios: false, interfaz: true, volumen: true, sesion: true })
        }
        property JsonObject notifications: JsonObject {
            property bool dnd: false
            property real dndUntil: 0
            property int timeout: 6
            property string corner: "arriba-derecha"
            property int keepDays: 7
            property int max: 200
            property bool nowPlaying: false
            property bool quietFull: true            // hold notices while an app fills the screen
            property list<string> muted: []
        }
        property JsonObject clipboard: JsonObject {
            property bool enabled: true
            property bool images: true
            property bool persist: false
            property bool guard: true
            property int limit: 120
            property int ttlHours: 24
            property list<string> exclude: ["keepassxc", "bitwarden", "1password", "proton-pass", "enpass", "gnome.secrets", "seahorse", "kwalletmanager"]
        }
        property JsonObject capture: JsonObject {
            property bool save: true
            property bool copy: true
            property bool pointer: false
            property string folder: ""               // empty: Capturas, inside the pictures folder
            property string mode: "sector"           // sector | ventana | pantalla
        }
        property JsonObject audio: JsonObject { property bool boost: false; property int step: 4 }
        property JsonObject light: JsonObject {
            property bool ddc: true
            property int step: 5
            property bool night: false
            property int kelvin: 4500
            property int gamma: 100
        }
        property JsonObject perf: JsonObject { property int interval: 1000; property string field: "cpu" }
        property JsonObject lock: JsonObject {
            property int afterMinutes: 10
            property int screenOffMinutes: 15
            property int lockedOffMinutes: 1         // the same once locked; 0 leaves it lit
            property bool beforeSleep: true
            property bool preview: false             // show notification contents while locked
            property bool agent: true                // ask for the administrator's password (polkit)
        }
        property JsonObject input: JsonObject { property var touchpad: ({}) }
        property JsonObject displays: JsonObject { property var monitors: ({}) }
        property JsonObject network: JsonObject { property var dns: ({}) }      // connection uuid, or "*" -> { id, v4, v6 }
        property JsonObject bluetooth: JsonObject { property bool off: false }   // switched off here: it stays off after a restart
        property JsonObject launcher: JsonObject {
            property var uses: ({})                  // desktop id -> times opened
            property bool keysOnly: true             // the list answers to the arrows, never to the pointer
        }
        property JsonObject pointer: JsonObject {
            property bool on: true
            property int size: 24                    // 24 | 32 | 48
            property var before: ({})                // { theme, size }: the one to go back to
        }
        property JsonObject weather: JsonObject {
            property bool on: true
            property var place: ({})                 // { name, region, lat, lon }; nothing is asked without one
            property string unit: ""                 // c | f, "" as the system measures
            property string wind: ""                 // kmh | ms | mph, likewise
            property bool sun: true                  // the light of the dashboard rises and sets with it
        }
        property JsonObject quick: JsonObject { property list<string> apps: [] }
    }
}
