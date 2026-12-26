import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings.pages

// "Ajustes": an index you read, not a wall of icons. Each entry shows the state
// it governs; the page opens beside it.
FocusScope {
    id: s
    readonly property real presence: 0.42
    readonly property real cover: 0.97
    readonly property real k: Theme.k
    readonly property real mx: Math.max(56 * k, width * 0.055)
    property string page: Shell.intent?.page && index.some(p => p.id === Shell.intent.page) ? Shell.intent.page : Shell.settingsPage
    property string query: ""
    onPageChanged: { Shell.settingsPage = page; body.contentY = 0 }

    readonly property var index: [
        { id: "pantallas", text: "Pantallas", note: Hypr.monitors.length ? Hypr.monitors.length + (Hypr.monitors.length === 1 ? " conectada" : " conectadas") : "Modos, color y brillo", about: "Resolución, disposición y color de cada monitor.", words: "resolución frecuencia hercios escala escalado orientación girar vrr freesync hdr profundidad color ddc rgb contraste temperatura filtro nocturno brillo monitor" },
        { id: "sonido", text: "Sonido", note: Audio.hasSink ? Audio.nameOf(Audio.sink) : "Sin salida", about: "Por dónde suena, por dónde escucha y cuánto.", words: "volumen micrófono salida entrada auriculares altavoces aplicaciones mezclador silencio" },
        { id: "red", text: "Red", note: Net.label, about: "Wi-Fi y conexión por cable.", words: "wifi internet contraseña cable ethernet conexión" },
        { id: "bluetooth", text: "Bluetooth", note: Blue.label, about: "Dispositivos cercanos y enlazados.", words: "emparejar auriculares ratón teclado dispositivo" },
        { id: "touchpad", text: "Panel táctil", note: Engine.touchpads.length ? "Desplazamiento y gestos" : "No detectado", about: "Cómo responde a tus dedos.", words: "touchpad natural tocar clic velocidad aceleración gestos bordes escribir" },
        { id: "color", text: "Color", note: Config.theme.locked ? "Paleta " + Config.theme.locked : "Sigue al fondo", about: "La paleta sale del fondo de pantalla. Aquí decides cuánto.", words: "tema paleta acento oscuro claro contraste kitty dolphin sddm" },
        { id: "fondos", text: "Fondos", note: Walls.items.length + " en la biblioteca", about: "Dónde buscar, cómo encajar y cuándo cambiar.", words: "wallpaper carpeta rotación transición wallhaven encaje" },
        { id: "letra", text: "Letra e iconos", note: Type.text, about: "La voz escrita del sistema y el aspecto de tus archivos.", words: "fuente tipografía iconos papirus carpeta tamaño escala interfaz" },
        { id: "movimiento", text: "Movimiento", note: ({ completo: "Efectos completos", equilibrado: "Equilibrado", reducido: "Efectos reducidos" })[Config.ui.effects], about: "Profundidad, transparencia y ritmo.", words: "animaciones transparencia efectos cristal barra 3d reducir" },
        { id: "avisos", text: "Avisos", note: Notices.dnd ? "No molestar" : "Activos", about: "Qué te interrumpe y cómo suena.", words: "notificaciones sonidos no molestar silenciar duración" },
        { id: "portapapeles", text: "Portapapeles", note: Config.clipboard.enabled ? "Guarda historial" : "Apagado", about: "Qué se recuerda, cuánto tiempo y qué nunca.", words: "historial privacidad contraseñas excluir limpiar" },
        { id: "energia", text: "Energía y bloqueo", note: Energy.supported ? Energy.info[Energy.active]?.name ?? Energy.active : "", about: "Cuándo descansar y cuándo cerrar la puerta.", words: "bloquear pantalla suspender apagar perfil batería inactividad" },
        { id: "sistema", text: "Sistema", note: Engine.machine.kernel ?? "", about: "El equipo y la propia NOCTRA.", words: "versión kernel acerca restaurar configuración" }
    ]
    function norm(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    readonly property var shown: query ? index.filter(p => norm(p.text + " " + p.words).includes(norm(query))) : index
    readonly property var entry: index.find(p => p.id === page) ?? index[0]
    readonly property var pages: ({ pantallas: cDisplays, sonido: cSound, red: cNetwork, bluetooth: cBlue, touchpad: cTouch, color: cColor, fondos: cWalls, letra: cType, movimiento: cMotion, avisos: cNotices, portapapeles: cClips, energia: cEnergy, sistema: cSystem })
    Component { id: cDisplays; Displays {} }
    Component { id: cSound; Sound {} }
    Component { id: cNetwork; Network {} }
    Component { id: cBlue; Bluetooth {} }
    Component { id: cTouch; Touchpad {} }
    Component { id: cColor; Colour {} }
    Component { id: cWalls; Wallpapers {} }
    Component { id: cType; Typeface {} }
    Component { id: cMotion; Movement {} }
    Component { id: cNotices; Alerts {} }
    Component { id: cClips; Memory {} }
    Component { id: cEnergy; Rest {} }
    Component { id: cSystem; Machine {} }

    function go(d) { const i = shown.findIndex(p => p.id === page); const n = shown[Math.max(0, Math.min(shown.length - 1, i + d))]; if (n) page = n.id }
    Keys.onDownPressed: go(1)
    Keys.onUpPressed: go(-1)
    Keys.onPressed: e => { if (e.text === "/" || (e.key === Qt.Key_F && e.modifiers & Qt.ControlModifier)) { seek.input.forceActiveFocus(); e.accepted = true } }

    // --- the index ---------------------------------------------------------------------
    Float {
        order: 0; depth: 0.25
        x: s.mx; y: 72 * s.k; width: 330 * s.k; height: s.height - y - 40 * s.k
        Field { id: seek; width: parent.width - 30 * s.k; glyph: "search"; placeholder: "Buscar un ajuste"; onEdited: t => { s.query = t; if (s.shown.length && !s.shown.some(p => p.id === s.page)) s.page = s.shown[0].id }
            input.Keys.onDownPressed: s.go(1); input.Keys.onUpPressed: s.go(-1); onAccepted: s.forceActiveFocus() }
        Column {
            y: 84 * s.k; width: parent.width
            readonly property real slot: Math.min(58 * s.k, (parent.height - y - 30 * s.k) / Math.max(1, s.index.length))
            Repeater {
                model: s.shown
                Item {
                    id: nav
                    required property var modelData
                    readonly property bool on: modelData.id === s.page
                    width: parent.width; height: parent.slot + (on ? 16 * s.k : 0)
                    Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                    Txt {
                        id: nm; text: nav.modelData.text; size: Math.round(28 * s.k); weight: nav.on ? 600 : 480; transformOrigin: Item.Left
                        color: nav.on ? Theme.ink : nh.containsMouse ? Theme.inkSoft : Theme.alpha(Theme.ink, 0.40)
                        y: nav.on ? 2 * s.k : (nav.height - height) / 2
                        Behavior on color { ColorAnimation { duration: Motion.quick } }
                    }
                    Txt { visible: opacity > 0; opacity: nav.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.base } } text: nav.modelData.note; size: Type.caption; color: Theme.accent; y: nm.y + nm.height + 1 * s.k; width: parent.width - 30 * s.k }
                    Tap { id: nh; anchors.fill: parent; onClicked: { Sounds.play("interfaz"); s.page = nav.modelData.id } }
                }
            }
            Txt { visible: s.shown.length === 0; text: "Ningún ajuste coincide"; tone: 2 }
        }
    }

    // --- the page -------------------------------------------------------------------------
    Float {
        order: 2; depth: 0.55
        readonly property real room: s.width - x - s.mx
        x: s.mx + 390 * s.k; y: 60 * s.k; width: Math.min(room, 1180 * s.k); height: s.height - y
        Scroller {
            id: body
            anchors.fill: parent
            Column {
                width: parent.width; spacing: 6 * s.k
                Txt { text: s.entry.text; size: Type.display1; weight: 620 }
                Txt { text: s.entry.about; size: Type.lead; tone: 1; bottomPadding: 30 * s.k }
            }
            Loader {
                id: host
                width: parent.width
                sourceComponent: s.pages[s.page]
                onSourceComponentChanged: turn.restart()
                ParallelAnimation { id: turn
                    NumberAnimation { target: host; property: "opacity"; from: 0; to: 1; duration: Motion.base }
                    NumberAnimation { target: slide; property: "y"; from: 22 * s.k; to: 0; duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                transform: Translate { id: slide }
            }
            Item { width: 1; height: 80 * s.k }
        }
    }
}
