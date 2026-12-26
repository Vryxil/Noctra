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

    readonly property var notes: ({
        pantallas: Hypr.monitors.length ? Hypr.monitors.length + (Hypr.monitors.length === 1 ? " conectada" : " conectadas") : "Modos, color y brillo",
        sonido: Audio.hasSink ? Audio.nameOf(Audio.sink) : "Sin salida",
        red: Net.label,
        bluetooth: Blue.label,
        touchpad: Engine.touchpads.length ? "Desplazamiento y gestos" : "No detectado",
        color: Config.theme.locked ? "Paleta " + Config.theme.locked : "Sigue al fondo",
        fondos: Walls.items.length + " en la biblioteca",
        letra: Type.text,
        panel: ({ fija: "Opacidad al " + Math.round(Config.ui.barOpacity * 100) + " %", auto: "Aparece en el borde", oculta: "Oculto" })[Config.ui.bar],
        movimiento: ({ completo: "Efectos completos", equilibrado: "Equilibrado", reducido: "Efectos reducidos" })[Config.ui.effects],
        aplicaciones: "Navegador, correo, vídeo…",
        atajos: Binds.list.length ? Binds.list.length + " en uso" : "Teclas y qué hacen",
        avisos: Notices.dnd ? "No molestar" : "Activos",
        portapapeles: Config.clipboard.enabled ? "Guarda historial" : "Apagado",
        capturas: Config.capture.save ? "En " + Paths.pretty(Shots.folder).split("/").pop() : "Solo al portapapeles",
        energia: Energy.supported ? Energy.info[Energy.active]?.name ?? Energy.active : "",
        sistema: Engine.machine.kernel ?? ""
    })
    readonly property var index: Shell.pages.map(p => Object.assign({ note: notes[p.id] ?? "" }, p))
    function norm(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    readonly property var shown: query ? index.filter(p => norm(p.text + " " + p.words).includes(norm(query))) : index
    readonly property var entry: index.find(p => p.id === page) ?? index[0]
    readonly property var pages: ({ pantallas: cDisplays, sonido: cSound, red: cNetwork, bluetooth: cBlue, touchpad: cTouch, color: cColor, fondos: cWalls, letra: cType, movimiento: cMotion, avisos: cNotices, atajos: cKeys, panel: cBar, aplicaciones: cDefaults, portapapeles: cClips, capturas: cShots, energia: cEnergy, sistema: cSystem })
    Component { id: cDisplays; Displays {} }
    Component { id: cShots; Captures {} }
    Component { id: cSound; Sound {} }
    Component { id: cNetwork; Network {} }
    Component { id: cBlue; Bluetooth {} }
    Component { id: cTouch; Touchpad {} }
    Component { id: cColor; Colour {} }
    Component { id: cWalls; Wallpapers {} }
    Component { id: cType; Typeface {} }
    Component { id: cMotion; Movement {} }
    Component { id: cNotices; Alerts {} }
    Component { id: cKeys; Shortcuts {} }
    Component { id: cBar; TopBar {} }
    Component { id: cDefaults; Defaults {} }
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
