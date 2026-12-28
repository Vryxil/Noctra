import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services
import qs.components

// Open, save, choose a folder: what every application shows when it needs a
// file. Requests come from the desktop portal (noctrad) or from NOCTRA itself.
PanelWindow {
    id: w
    readonly property real k: Theme.k
    property var queue: []
    readonly property var ask: queue[0] ?? null
    property bool lit: false
    readonly property bool saving: ask?.mode === "save"
    readonly property bool wantsDir: ask?.mode === "folder" || ask?.mode === "saveMany"
    screen: Shell.screen
    visible: ask !== null || veil.opacity > 0.004
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-archivos"
    WlrLayershell.keyboardFocus: ask ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    // --- where we are -------------------------------------------------------------------------------
    property string path: ""                    // "" is the recent list
    property bool writable: false
    property var raw: []
    property int filtered: 0
    property string trouble: ""
    property var places: []
    property var trail: []                      // folders behind us
    property string query: ""
    property int filter: 0
    property var choices: ({})
    property var picked: []                     // paths
    property int cursor: -1
    property int anchor: -1
    property string name: ""
    property bool clash: false                  // the name exists and has been warned about
    property bool naming: false                 // typing a new folder
    property int _turn: 0
    property bool settled: false           // there is an answer to show
    readonly property var items: {
        const q = query.toLowerCase(), s = Config.files.sort, r = raw.filter(i => !q || i.name.toLowerCase().includes(q))
        const by = s === "nombre" ? (a, b) => a.name.localeCompare(b.name, undefined, { numeric: true }) : s === "tamaño" ? (a, b) => (b.size ?? 0) - (a.size ?? 0) : (a, b) => b.mtime - a.mtime
        return r.sort((a, b) => (b.dir - a.dir) || by(a, b))
    }
    readonly property var chosen: picked.map(p => raw.find(i => i.path === p)).filter(x => x)
    readonly property var focus_: chosen.find(i => i.path === items[cursor]?.path) ?? chosen[chosen.length - 1] ?? null
    readonly property var app: ask?.app ? DesktopEntries.applications.values.length && DesktopEntries.heuristicLookup(ask.app) : null
    readonly property string who: { if (!ask || ask.own) return ""; const s = String(ask.app).split(".").pop(); return app?.name ?? (s ? s[0].toUpperCase() + s.slice(1) : "") }
    readonly property bool ready: !ask ? false : saving ? name.trim() !== "" && !name.includes("/") && writable && path !== "" : wantsDir ? path !== "" || chosen.some(i => i.dir) : chosen.some(i => !i.dir)

    Connections {
        target: Engine
        function onEvent(name, data) {
            // Programs outside a sandbox do not say who they are; the window in front does.
            if (name === "files.ask") w.push(Object.assign(data, { app: data.app || ToplevelManager.activeToplevel?.appId || "" }))
            else if (name === "files.gone") w.drop(data)
        }
    }
    Connections {
        target: Shell
        function onPick(kind) {
            const back = Shell.active, page = Shell.settingsPage, dir = kind !== "images"
            Shell.close()
            w.push({ id: "", own: true, mode: dir ? "folder" : "open", multiple: !dir, app: "", title: kind === "captures" ? Lang.t("Una carpeta para tus capturas") : kind === "downloads" ? Lang.t("Una carpeta para lo que descargues") : kind === "steam" ? Lang.t("La carpeta de Steam que contiene «steamapps»") : dir ? Lang.t("Una carpeta para tus fondos") : Lang.t("Imágenes para tus fondos"), accept: dir ? Lang.t("Usar esta carpeta") : Lang.t("Añadir"),
                filters: dir ? [] : [{ name: Lang.t("Imágenes"), globs: [], mimes: ["image/*"] }], filter: 0, choices: [], folder: "", name: "",
                done: paths => {
                    if (paths.length && kind === "captures") Config.capture.folder = Paths.pretty(paths[0])
                    else if (paths.length && kind === "downloads") Config.wallpaper.downloads = Paths.pretty(paths[0])
                    else if (paths.length && kind === "steam") Config.live.library = Paths.pretty(paths[0])
                    else if (paths.length && dir) { const p = Paths.pretty(paths[0]); if (!Config.wallpaper.dirs.includes(p)) Config.wallpaper.dirs = [...Config.wallpaper.dirs, p] }
                    else if (paths.length) Walls.importFiles(paths)
                    if (back) Shell.open(back, { page: page })
                } })
        }
    }
    function push(a) {
        queue = [...queue, a]
        if (queue.length === 1) begin()
    }
    function drop(id) {
        const first = ask?.id === id
        queue = queue.filter(a => a.id !== id)
        if (first) queue.length ? begin() : (lit = false)
    }
    function begin() {
        const a = ask
        Shell.screen = Shell.focusedScreen()
        query = ""; picked = []; cursor = -1; anchor = -1; clash = false; naming = false; trail = []; raw = []; path = ""; trouble = ""; settled = false
        filter = Math.max(0, a.filter); name = a.name ?? ""
        const c = {}; for (const x of a.choices) c[x.id] = x.value || (x.options[0]?.id ?? "false"); choices = c
        Engine.call("files.places", {}, l => w.places = l)
        const start = a.folder || (a.mode === "open" ? "" : Config.files.last || Paths.home)
        go(start, true, [Config.files.last, Paths.home])   // programs may propose a folder that is not there
        lit = true
        Qt.callLater(rest)
    }
    function rest() { saving ? nameField.take() : lap.forceActiveFocus() }
    function finish(paths) {
        const a = ask
        if (!a) return
        if (path) Config.files.last = path
        if (a.own) a.done(paths)
        else Engine.call("files.answer", paths.length ? { id: a.id, paths: paths, filter: a.filters.length ? filter : -1, choices: choices } : { id: a.id, cancel: true })
        queue = queue.slice(1)
        queue.length ? begin() : (lit = false)
    }
    function rules() { const f = ask?.filters[filter]; return { globs: saving ? [] : f?.globs ?? [], mimes: saving ? [] : f?.mimes ?? [], dirsOnly: wantsDir, hidden: Config.files.hidden } }
    function go(p, quiet, spare) {
        const turn = ++_turn
        Engine.call(p ? "files.list" : "files.recent", Object.assign({ path: p }, rules()), r => {
            if (turn !== _turn) return
            if (!quiet) trail = [...trail, path]
            settled = true; path = r.path; raw = r.items; writable = r.writable; filtered = r.filtered; trouble = ""; query = ""; clash = false
            picked = []; cursor = -1; anchor = -1; grid.contentY = 0; list.contentY = 0
            if (!p && quiet && spare && !r.items.length) go(Config.files.last || Paths.home, true, [Paths.home])
        }, e => { if (turn !== _turn) return; const next = (spare ?? []).filter(x => x && x !== p); if (next.length) go(next[0], true, next.slice(1)); else { trouble = e; settled = true } })
    }
    function reload() { const p = path; go(p, true) }
    function up() { if (path && path !== "/") go(path.replace(/\/[^/]+$/, "") || "/") }
    function back() { if (!trail.length) return; const t = trail.slice(), p = t.pop(); trail = t; go(p, true) }
    function pick(i, e) {
        const it = items[i]
        if (!it) return
        cursor = i
        if (ask.multiple && e && (e.modifiers & Qt.ShiftModifier) && anchor >= 0) { const [a, b] = [Math.min(anchor, i), Math.max(anchor, i)]; picked = items.slice(a, b + 1).filter(x => x.dir === wantsDir).map(x => x.path) }
        else if (ask.multiple && e && (e.modifiers & Qt.ControlModifier)) { picked = picked.includes(it.path) ? picked.filter(p => p !== it.path) : [...picked, it.path]; anchor = i }
        else { picked = [it.path]; anchor = i }
        if (saving && !it.dir) { name = it.name; clash = false }
    }
    function act(i) { const it = items[i]; if (!it) return; if (it.dir) go(it.path); else if (!wantsDir) { pick(i); accept() } }
    function accept() {
        if (!ready) return
        if (saving) {
            const full = (path === "/" ? "" : path) + "/" + name.trim()
            Engine.call("files.check", { path: full }, r => {
                if (r.dir) go(full)
                else if (r.exists && !clash) clash = true
                else finish([full])
            })
        } else if (ask.mode === "folder") finish(chosen.some(i => i.dir) ? chosen.filter(i => i.dir).map(i => i.path).slice(0, ask.multiple ? 99 : 1) : [path])
        else if (ask.mode === "saveMany") { const d = chosen.find(i => i.dir)?.path ?? path; finish(ask.files.map(f => d + "/" + f)) }
        else finish(chosen.filter(i => !i.dir).map(i => i.path))
    }
    function typed(t) {
        if (t.startsWith("/") || t.startsWith("~")) return
        query = t; cursor = t && items.length ? 0 : -1
    }
    function jump(t) { if (t.startsWith("/") || t.startsWith("~")) Engine.call("files.check", { path: t }, r => { if (r.dir) go(r.path); else if (r.exists) { go(r.path.replace(/\/[^/]+$/, "") || "/") } else trouble = Lang.t("No existe ") + t }); else if (items.length) act(Math.max(0, cursor)) }
    function weigh(b) { return b === undefined ? "" : b < 1000 ? b + " B" : b < 1e6 ? (b / 1e3).toFixed(0) + " kB" : b < 1e9 ? Lang.decimal((b / 1e6).toFixed(1)) + " MB" : Lang.decimal((b / 1e9).toFixed(2)) + " GB" }
    function when(ms) { const d = new Date(ms), n = new Date(), days = Math.round((new Date(n.getFullYear(), n.getMonth(), n.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 864e5); return days === 0 ? Lang.t("Hoy, ") + Qt.formatTime(d, "HH:mm") : days === 1 ? Lang.t("Ayer") : days < 7 ? Lang.locale.dayName(d.getDay()) : Lang.day(d, n.getFullYear() !== d.getFullYear()) }

    // --- the room ---------------------------------------------------------------------------------------
    Rectangle { id: veil; anchors.fill: parent; color: Theme.abyss; opacity: w.lit ? 0.58 : 0; Behavior on opacity { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick } } }
    MouseArea { anchors.fill: parent; onClicked: w.finish([]) }

    Pane {
        id: sheet
        width: Math.min(w.width - 96 * w.k, 1240 * w.k); height: Math.min(w.height - 96 * w.k, 800 * w.k)
        anchors.centerIn: parent; anchors.verticalCenterOffset: (1 - o) * 26 * w.k
        radius: Theme.rLarge; density: Math.max(0.86, Config.ui.density); glow: 0.16; depth: 60 * w.k; shade: 0.6
        property real o: w.lit ? 1 : 0
        opacity: o; scale: 0.975 + 0.025 * o
        Behavior on o { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: w.lit ? Motion.settle : Motion.leave } }
        MouseArea { anchors.fill: parent }

        FocusScope {
            id: keys
            anchors.fill: parent; focus: true
            Item { id: lap; focus: true }          // where focus rests: a scope would hand it back to the last field
            Keys.onEscapePressed: w.naming ? w.naming = false : w.query ? (find.text = "", w.query = "") : w.finish([])
            Keys.onPressed: e => {
                // Text fields answer for their own keys. Without this, Enter would
                // accept twice and walk over the warning about replacing a file.
                if (nm.activeFocus || find.input.activeFocus || fresh.input.activeFocus) return
                const cols = Config.files.view === "lista" ? 1 : Math.max(1, Math.floor(grid.width / grid.cellWidth)), step = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -cols, [Qt.Key_Down]: cols }[e.key]
                const held = e.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier), many = !!w.ask?.multiple
                // As with the pointer: Shift stretches the choice, Ctrl walks without touching it and Space marks.
                if (step && w.items.length && (!held || many && (held === Qt.ShiftModifier || held === Qt.ControlModifier))) { const i = Math.max(0, Math.min(w.items.length - 1, w.cursor < 0 ? 0 : w.cursor + step)); if (held === Qt.ControlModifier) w.cursor = i; else w.pick(i, e); grid.positionViewAtIndex(i, GridView.Contain); list.positionViewAtIndex(i, ListView.Contain) }
                else if (e.key === Qt.Key_Space && many && w.cursor >= 0 && (!held || held === Qt.ControlModifier)) { if (w.items[w.cursor]?.dir === w.wantsDir) w.pick(w.cursor, { modifiers: Qt.ControlModifier }) }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.cursor >= 0 && w.items[w.cursor]?.dir && !w.ready && !w.wantsDir ? w.act(w.cursor) : w.accept()
                else if (e.key === Qt.Key_Backspace) w.up()
                else if (e.key === Qt.Key_A && (e.modifiers & Qt.ControlModifier) && w.ask?.multiple) w.picked = w.items.filter(i => i.dir === w.wantsDir).map(i => i.path)
                else if (e.key === Qt.Key_H && (e.modifiers & Qt.ControlModifier)) { Config.files.hidden = !Config.files.hidden; w.reload() }
                else if (e.key === Qt.Key_L && (e.modifiers & Qt.ControlModifier)) { find.text = w.path + "/"; find.input.forceActiveFocus() }
                else if (e.text && e.text >= " " && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier))) { find.text = e.text; find.input.forceActiveFocus(); find.input.cursorPosition = 1; w.typed(e.text) }
                else return
                e.accepted = true
            }

            // Places: words, the way the settings speak.
            Scroller {
                id: side
                x: 34 * w.k; y: 36 * w.k; width: 190 * w.k; height: parent.height - 72 * w.k; spacing: 2 * w.k
                Repeater {
                    model: [{ name: Lang.t("Recientes"), path: "", group: "" }, ...w.places]
                    Column {
                        id: pl
                        required property var modelData
                        required property int index
                        readonly property bool on: modelData.path === w.path
                        readonly property bool opens: index > 0 && modelData.group !== "" && w.places[index - 2]?.group !== modelData.group
                        visible: index > 0 || !w.wantsDir && !w.saving
                        width: side.width
                        Txt { visible: pl.opens; text: Lang.said(pl.modelData.group); size: Type.caption; tone: 2; topPadding: 20 * w.k; bottomPadding: 6 * w.k }
                        Item { width: parent.width; height: 38 * w.k
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: pl.modelData.path === Paths.home ? Lang.t("Inicio") : pl.modelData.name; size: Type.lead; weight: pl.on ? 600 : 460; color: pl.on ? Theme.ink : ph.containsMouse ? Theme.inkSoft : Theme.inkMute; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                            Tap { id: ph; anchors.fill: parent; onClicked: w.go(pl.modelData.path) } }
                    }
                }
            }

            Item {
                id: room
                anchors { left: side.right; leftMargin: 34 * w.k; right: parent.right; rightMargin: 34 * w.k; top: parent.top; topMargin: 32 * w.k; bottom: foot.top; bottomMargin: 18 * w.k }
                // What is being asked, in a sentence.
                Row {
                    id: headline
                    spacing: 14 * w.k; height: 40 * w.k
                    AppIcon { visible: w.app ? true : false; entry: w.app; size: 34 * w.k; anchors.verticalCenter: parent.verticalCenter }
                    Txt { anchors.verticalCenter: parent.verticalCenter; size: Type.title; width: Math.min(implicitWidth, room.width - 60 * w.k)
                        text: w.ask?.own ? w.ask.title : (w.who || Lang.t("Una aplicación")) + (w.saving ? Lang.t(" quiere guardar un archivo") : w.ask?.mode === "saveMany" ? Lang.t(" quiere guardar ") + (w.ask.files.length) + Lang.t(" archivos") : w.ask?.mode === "folder" ? Lang.t(" pide una carpeta") : w.ask?.multiple ? Lang.t(" pide archivos") : Lang.t(" pide un archivo")) }
                }
                Item {
                    id: way
                    anchors { top: headline.bottom; topMargin: 14 * w.k; left: parent.left; right: parent.right } height: Theme.control
                    Row {
                        id: crumbs
                        height: parent.height; x: -8 * w.k
                        readonly property var parts: { const h = Paths.home, p = w.path; if (!w.settled) return []; if (!p) return [{ t: Lang.t("Recientes"), p: "" }]; const inHome = p === h || p.startsWith(h + "/"), out = [inHome ? { t: Lang.t("Inicio"), p: h } : { t: Lang.t("Equipo"), p: "/" }]; let acc = inHome ? h : ""; for (const s of p.slice(inHome ? h.length : 0).split("/").filter(x => x)) { acc += "/" + s; out.push({ t: s, p: acc }) } return out.length > 5 ? [out[0], { t: "…", p: out[out.length - 4].p }, ...out.slice(-3)] : out }
                        Repeater { model: crumbs.parts
                            Item { id: cr; required property var modelData; required property int index; readonly property bool last: index === crumbs.parts.length - 1
                                width: ct.implicitWidth + 16 * w.k + (last ? 0 : 14 * w.k); height: crumbs.height
                                Txt { id: ct; x: 8 * w.k; anchors.verticalCenter: parent.verticalCenter; text: cr.modelData.t; tone: cr.last ? 0 : ch.containsMouse ? 0 : 2; weight: cr.last ? 560 : 460; width: Math.min(implicitWidth, 180 * w.k) }
                                Glyph { visible: !cr.last; name: "right"; size: 14 * w.k; color: Theme.inkMute; anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right }
                                Tap { id: ch; anchors.fill: parent; enabled: !cr.last; onClicked: w.go(cr.modelData.p) } } }
                    }
                    Row {
                        anchors.right: parent.right; spacing: 6 * w.k; height: parent.height
                        Field { id: find; width: 220 * w.k; glyph: "search"; placeholder: Lang.t("Buscar o escribir ruta"); onEdited: t => w.typed(t); onAccepted: t => { w.jump(t); if (t.startsWith("/") || t.startsWith("~")) { text = ""; Qt.callLater(w.rest) } }
                            Keys.onDownPressed: lap.forceActiveFocus()
                            Connections { target: w; function onPathChanged() { find.text = "" } } }
                        Button { glyph: Config.files.view === "lista" ? "apps" : "list"; kind: "plain"; onClicked: Config.files.view = Config.files.view === "lista" ? "mosaico" : "lista" }
                        Button { glyph: "plus"; kind: "plain"; enabled: w.writable && w.path !== ""; active: w.naming; onClicked: { w.naming = !w.naming; if (w.naming) fresh.input.forceActiveFocus() } }
                    }
                }
                Row {
                    id: making
                    anchors { top: way.bottom; topMargin: 10 * w.k } height: w.naming ? Theme.control : 0; visible: w.naming; spacing: 8 * w.k
                    Field { id: fresh; width: 300 * w.k; placeholder: Lang.t("Nombre de la carpeta"); onAccepted: t => { if (t.trim()) Engine.call("files.mkdir", { path: w.path + "/" + t.trim() }, p => { w.naming = false; fresh.text = ""; w.go(p); lap.forceActiveFocus() }, e => w.trouble = e[0].toUpperCase() + e.slice(1)) } }
                    Button { text: Lang.t("Crear"); enabled: fresh.text.trim() !== ""; onClicked: fresh.accepted(fresh.text) }
                }
                Item {
                    id: hall
                    anchors { top: making.bottom; topMargin: 12 * w.k; bottom: parent.bottom; left: parent.left; right: aside.left; rightMargin: aside.width > 1 ? 26 * w.k : 0 }
                    clip: true
                    GridView {
                        id: grid
                        anchors.fill: parent; visible: Config.files.view !== "lista"; model: visible ? w.items : []
                        readonly property int cols: Math.max(2, Math.floor(width / (158 * w.k)))
                        cellWidth: Math.floor(width / cols); cellHeight: 170 * w.k; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 400 * w.k; reuseItems: false
                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            readonly property bool on: w.picked.includes(modelData.path)
                            readonly property bool off: w.saving && !modelData.dir && !on
                            width: grid.cellWidth; height: grid.cellHeight; opacity: off ? 0.6 : 1
                            Rectangle { anchors { fill: parent; margins: 4 * w.k } radius: Theme.r * 0.8; color: cell.on ? Theme.alpha(Theme.accent, w.picked.length > 1 && cell.index === w.cursor ? 0.4 : 0.24) : gh.containsMouse || cell.index === w.cursor ? Theme.wash : "transparent"; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                            Item { id: face; width: parent.width - 28 * w.k; height: 92 * w.k; x: 14 * w.k; y: 14 * w.k; scale: gh.pressed ? 0.96 : 1; Behavior on scale { NumberAnimation { duration: Motion.quick } }
                                Folder { visible: cell.modelData.dir; size: 78 * w.k; anchors.centerIn: parent }
                                Photo { visible: !!(cell.modelData.image || cell.modelData.thumb); anchors.fill: parent; radius: Theme.rSmall; source: visible ? Paths.url(cell.modelData.thumb ?? cell.modelData.path) : ""; decode: 300 }
                                AppIcon { visible: !cell.modelData.dir && !cell.modelData.image && !cell.modelData.thumb; anchors.centerIn: parent; size: 66 * w.k; entry: ({ name: cell.modelData.name }); name: Quickshell.iconPath(cell.modelData.icon ?? "", true) ? cell.modelData.icon : cell.modelData.generic ?? "" }
                            }
                            Txt { anchors { top: face.bottom; topMargin: 9 * w.k; horizontalCenter: parent.horizontalCenter } width: Math.min(implicitWidth, parent.width - 24 * w.k); text: cell.modelData.name; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 2; horizontalAlignment: Text.AlignHCenter; size: Type.caption + 1; weight: cell.on ? 560 : 460; tone: cell.on ? 0 : 1 }
                            Tap { id: gh; anchors.fill: parent; onClicked: e => { lap.forceActiveFocus(); w.pick(cell.index, e) } onDoubleClicked: w.act(cell.index) }
                        }
                    }
                    ListView {
                        id: list
                        anchors.fill: parent; visible: Config.files.view === "lista"; model: visible ? w.items : []; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 400 * w.k
                        delegate: Item {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool on: w.picked.includes(modelData.path)
                            width: list.width; height: 46 * w.k; opacity: w.saving && !modelData.dir && !on ? 0.6 : 1
                            Rectangle { anchors.fill: parent; radius: Theme.rSmall; color: row.on ? Theme.alpha(Theme.accent, w.picked.length > 1 && row.index === w.cursor ? 0.4 : 0.24) : lh.containsMouse || row.index === w.cursor ? Theme.wash : "transparent" }
                            Folder { visible: row.modelData.dir; size: 28 * w.k; x: 12 * w.k; anchors.verticalCenter: parent.verticalCenter }
                            AppIcon { visible: !row.modelData.dir; size: 28 * w.k; x: 12 * w.k; anchors.verticalCenter: parent.verticalCenter; entry: ({ name: row.modelData.name }); name: Quickshell.iconPath(row.modelData.icon ?? "", true) ? row.modelData.icon : row.modelData.generic ?? "" }
                            Txt { x: 54 * w.k; width: parent.width - 260 * w.k; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.name; elide: Text.ElideMiddle; weight: row.on ? 560 : 460; tone: row.on || row.modelData.dir ? 0 : 1 }
                            Txt { anchors { right: parent.right; rightMargin: 116 * w.k; verticalCenter: parent.verticalCenter } text: w.weigh(row.modelData.size); size: Type.caption; tone: 2 }
                            Txt { anchors { right: parent.right; rightMargin: 14 * w.k; verticalCenter: parent.verticalCenter } text: w.when(row.modelData.mtime); size: Type.caption; tone: 2 }
                            Tap { id: lh; anchors.fill: parent; onClicked: e => { lap.forceActiveFocus(); w.pick(row.index, e) } onDoubleClicked: w.act(row.index) }
                        }
                    }
                    Column {
                        visible: w.items.length === 0; anchors.centerIn: parent; spacing: 6 * w.k; width: parent.width * 0.7
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; size: Type.lead; text: !w.settled ? "" : w.query ? Lang.t("Nada se llama así aquí") : w.wantsDir ? Lang.t("No hay carpetas dentro") : Lang.t("Está vacía") }
                        Txt { visible: w.filtered > 0 && !w.wantsDir; width: parent.width; horizontalAlignment: Text.AlignHCenter; tone: 2; wrapMode: Text.Wrap; text: w.filtered === 1 ? Lang.t("Hay un archivo de otro tipo") : Lang.t("Hay ") + w.filtered + Lang.t(" archivos de otro tipo") }
                    }
                }
                // What you are about to hand over, seen large.
                Item {
                    id: aside
                    readonly property var it: w.focus_ && !w.focus_.dir ? w.focus_ : null
                    property var kept: null
                    onItChanged: if (it) kept = it
                    // Its room is always kept: the files must not move under the pointer.
                    anchors { right: parent.right; top: hall.top; bottom: parent.bottom } width: !w.saving && !w.wantsDir && room.width > 640 * w.k ? 244 * w.k : 0; visible: width > 0
                    Column {
                        opacity: aside.it ? 0 : 1; width: 244 * w.k; spacing: 4 * w.k
                        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
                        readonly property int n: w.items.filter(i => !i.dir).length
                        Txt { width: parent.width; text: parent.n; size: Type.head; tone: 1 }
                        Txt { width: parent.width; wrapMode: Text.Wrap; tone: 2; text: (parent.n === 1 ? Lang.t("archivo") : Lang.t("archivos")) + (w.query ? Lang.t(" con ese nombre") : (w.ask?.filters[w.filter]?.mimes.length || w.ask?.filters[w.filter]?.globs.some(g => g !== "*")) ? Lang.t(" del tipo que pide") : "") }
                    }
                    Column {
                        opacity: aside.it ? 1 : 0; width: 244 * w.k; spacing: 5 * w.k
                        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
                        Item { width: parent.width; height: 210 * w.k
                            Photo { visible: !!(aside.kept?.image || aside.kept?.thumb); anchors.fill: parent; radius: Theme.r; source: visible ? Paths.url(aside.kept.thumb ?? aside.kept.path) : ""; decode: 640 }
                            AppIcon { visible: !(aside.kept?.image || aside.kept?.thumb); anchors.centerIn: parent; size: 128 * w.k; entry: ({ name: aside.kept?.name ?? "?" }); name: Quickshell.iconPath(aside.kept?.icon ?? "", true) ? aside.kept.icon : aside.kept?.generic ?? "" } }
                        Item { width: 1; height: 8 * w.k }
                        Txt { width: parent.width; text: aside.kept?.name ?? ""; size: Type.lead; weight: 560; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 3 }
                        Txt { width: parent.width; text: aside.kept?.kind ?? ""; tone: 1; wrapMode: Text.Wrap; maximumLineCount: 2 }
                        Txt { width: parent.width; text: aside.kept ? w.weigh(aside.kept.size) + "  ·  " + w.when(aside.kept.mtime) : ""; tone: 2 }
                        Txt { width: parent.width; visible: w.path === ""; text: aside.kept ? Paths.pretty(aside.kept.path.replace(/\/[^/]+$/, "")) : ""; tone: 2; size: Type.caption; elide: Text.ElideMiddle }
                    }
                }
            }

            // The answer. When saving, the name is the biggest thing on the sheet.
            Item {
                id: foot
                anchors { left: room.left; right: room.right; bottom: parent.bottom; bottomMargin: 30 * w.k }
                height: extra.height + (w.saving ? 72 * w.k : 0) + Theme.control + (extra.height ? 12 * w.k : 0)
                Row {
                    id: extra
                    spacing: 22 * w.k; height: w.ask?.choices.length ? Theme.control : 0; visible: height > 0
                    Repeater { model: w.ask?.choices ?? []
                        Row { id: co; required property var modelData; spacing: 10 * w.k; height: Theme.control
                            Txt { text: co.modelData.label; tone: 1; anchors.verticalCenter: parent.verticalCenter }
                            Switch { visible: co.modelData.options.length === 0; anchors.verticalCenter: parent.verticalCenter; checked: w.choices[co.modelData.id] === "true"; onToggled: v => w.choices = Object.assign({}, w.choices, { [co.modelData.id]: String(v) }) }
                            Tabs { visible: co.modelData.options.length > 0; options: co.modelData.options; value: w.choices[co.modelData.id]; onPicked: v => w.choices = Object.assign({}, w.choices, { [co.modelData.id]: v }) } } }
                }
                Item {
                    id: nameField
                    visible: w.saving; y: extra.height + (extra.height ? 12 * w.k : 0); width: parent.width; height: 58 * w.k
                    function take() { nm.forceActiveFocus(); const d = nm.text.lastIndexOf("."); nm.select(0, d > 0 ? d : nm.text.length) }
                    Rectangle { anchors.fill: parent; radius: height / 2; color: w.clash ? Theme.alpha(Theme.crit, 0.16) : nm.activeFocus ? Theme.washHover : Theme.wash; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                    TextInput { id: nm; anchors { fill: parent; leftMargin: 26 * w.k; rightMargin: 26 * w.k } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; color: Theme.ink; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; font { family: Type.display; pixelSize: Type.title; weight: 540 }
                        text: w.name; onTextEdited: { w.name = text; w.clash = false } onAccepted: w.accept()
                        Binding { target: nm; property: "text"; value: w.name }
                        Txt { visible: nm.text === ""; anchors.fill: parent; text: Lang.t("Ponle nombre"); tone: 2; size: Type.title } }
                }
                Item {
                    anchors.bottom: parent.bottom; width: parent.width; height: Theme.control
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - acts.width - 20 * w.k; tone: w.trouble || w.clash ? 0 : 2; color: w.trouble || w.clash ? Theme.crit : Theme.inkMute
                        text: w.trouble ? w.trouble[0].toUpperCase() + w.trouble.slice(1) : w.clash ? Lang.t("Ya hay un archivo con ese nombre.") : w.saving && w.path && !w.writable ? Lang.t("No tienes permiso para guardar aquí.") : w.saving && !w.path ? Lang.t("Elige dónde guardarlo.") : w.saving ? Lang.t("En ") + Paths.pretty(w.path)
                            : w.chosen.length > 1 ? w.chosen.length + Lang.t(" archivos, ") + w.weigh(w.chosen.reduce((s, i) => s + (i.size ?? 0), 0)) : w.wantsDir ? Paths.pretty(w.chosen.find(i => i.dir)?.path ?? w.path) : w.ask?.multiple ? Lang.t("Varios: Mayús + clic o flechas; Ctrl + flechas y Espacio para saltar") : "" }
                    Row {
                        id: acts
                        anchors.right: parent.right; spacing: 8 * w.k
                        // Each press moves to the next kind of file.
                        Button { visible: (w.ask?.filters.length ?? 0) > 1 || (w.ask?.filters.length === 1 && !w.ask.own); enabled: (w.ask?.filters.length ?? 0) > 1; kind: "plain"; text: w.ask?.filters[w.filter]?.name ?? ""; glyph: "layers"; onClicked: { w.filter = (w.filter + 1) % w.ask.filters.length; if (!w.saving) w.reload() } }
                        Button { text: Lang.t("Cancelar"); onClicked: w.finish([]) }
                        Button { kind: w.clash ? "danger" : "solid"; enabled: w.ready; text: w.clash ? Lang.t("Reemplazar") : w.ask?.accept || (w.saving || w.ask?.mode === "saveMany" ? Lang.t("Guardar") : w.ask?.mode === "folder" ? Lang.t("Elegir") : Lang.t("Abrir")); onClicked: w.accept() }
                    }
                }
            }
        }
    }
}
