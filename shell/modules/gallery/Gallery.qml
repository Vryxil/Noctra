import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Fondos": the chosen picture is the room you are standing in. The others
// pass in front of you in perspective.
FocusScope {
    id: g
    readonly property real presence: 0.2
    readonly property real cover: 1.0
    readonly property real k: Theme.k
    readonly property real mx: Math.max(56 * k, width * 0.05)
    property string shelf: Shell.intent?.shelf ?? "todos"      // todos | favoritos | en línea | wallpaper engine | collection
    property string query: ""
    property int hue: -1                   // 0..5 buckets, 6 neutral
    property string mode: "paseo"          // paseo | indice
    property bool tuning: false
    property string monitor: ""            // "" = every monitor
    property int index: 0
    readonly property bool online: shelf === "en línea"
    readonly property bool live: shelf === "wallpaper engine"
    readonly property bool owned: !online && !live
    readonly property var list: {
        if (online) return Walls.remote
        if (live) { const q = query.toLowerCase(); return Live.items.filter(i => !q || i.name.toLowerCase().includes(q)) }
        const q = query.toLowerCase(), c = Config.wallpaper.collections[shelf]
        return Walls.items.filter(i => (shelf === "todos" || (shelf === "favoritos" ? Walls.isFavorite(i.path) : c?.includes(i.path))) && (!q || (i.name + " " + i.folder).toLowerCase().includes(q)) && (hue < 0 || bucket(i) === hue))
    }
    readonly property var item: list[Math.min(index, list.length - 1)] ?? null
    property var tone: null
    function bucket(i) { return i.chroma < 0.03 ? 6 : Math.floor(((i.hue + 30) % 360) / 60) }
    function step(d) { if (list.length) index = Math.max(0, Math.min(list.length - 1, index + d)) }
    // Choosing is leaving: the change is meant to be watched on the desktop.
    property bool leaving: false
    function use() { if (!item || Walls.fetching) return; if (online) { leaving = true; Walls.download(item, monitor) } else if (live) { Live.use(item, monitor); Shell.close() } else { Walls.apply(item.path, monitor); Shell.close() } }
    Connections { target: Walls; function onApplied() { if (g.leaving) Shell.close() } function onTroubleChanged() { if (Walls.trouble) g.leaving = false } function onFound() { g.fresh = true; g.index = 0; Qt.callLater(front) }
        function onChanging() { if (!g.owned) return; if (!g.fresh) g.facing = g.item?.path ?? ""; g.fresh = true; Qt.callLater(g.settle) } }
    // The views follow what they had in front when the list changes under them. Not
    // with a new answer: until it is in place, nothing they say about where they are counts.
    property bool fresh: false
    function front() { fresh = false; walk.currentIndex = Qt.binding(() => g.index); walk.positionViewAtIndex(g.index, PathView.Center); idx.positionViewAtBeginning() }
    // The folder changed, or something was erased: the same picture stays in front or,
    // if it is the one that left, the next one takes its place.
    property string facing: ""
    function settle() {
        const i = list.findIndex(x => x.path === facing)
        if (i >= 0) index = i
        fresh = false; walk.currentIndex = Qt.binding(() => g.index); walk.positionViewAtIndex(index, PathView.Center); idx.positionViewAtIndex(index, GridView.Contain)
    }
    // Erasing is for good, so it is asked twice, and the second time cannot be the
    // tail of a double click nor a key held down.
    property string doomed: ""
    property real since: 0
    function erase(i) {
        if (!owned || !Walls.erasable(list[i])) return
        const path = list[i].path
        if (doomed !== path) { index = i; doomed = path; since = Date.now(); calm.restart(); return }
        if (Date.now() - since < 450) return
        doomed = ""
        Walls.erase(path)
    }
    Timer { id: calm; interval: 3500; onTriggered: g.doomed = "" }
    component Erase: Button { property var of; property int at; readonly property bool sure: !!of && g.doomed === of.path
        glyph: "trash"; kind: sure ? "danger" : "soft"; text: sure ? Lang.t("Eliminar para siempre") : ""; onClicked: g.erase(at) }
    onListChanged: if (index >= list.length) index = Math.max(0, list.length - 1)
    onShelfChanged: Qt.callLater(enter)      // once `online` has followed
    function enter() {
        index = Math.max(0, live ? Live.items.findIndex(i => i.dir === Live.of(room.scr)?.dir) : owned ? list.findIndex(i => i.path === Walls.pathFor(room.scr)) : 0); soon.stop()
        if (owned) walk.positionViewAtIndex(index, PathView.Center)      // start at the one in use
        if (live) Live.look()
        find.text = online ? Walls.typed : query
        if (!online) { forceActiveFocus(); return }
        find.input.forceActiveFocus(); find.input.selectAll()
        Walls.search(find.text)
    }
    onIndexChanged: if (online && index > list.length - 9) Walls.more()
    // Online, writing is searching, wherever the focus is; the arrows walk what was found.
    Timer { id: soon; interval: 480; onTriggered: Walls.search(find.text) }
    function typed(e) {
        if (!online || e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        const back = e.key === Qt.Key_Backspace
        if (!back && !(e.text > " " && e.key !== Qt.Key_Delete && e.key !== Qt.Key_Escape)) return
        find.input.forceActiveFocus(); find.input.deselect(); find.input.cursorPosition = find.text.length
        find.text = back ? find.text.slice(0, -1) : find.text + e.text
        soon.restart(); e.accepted = true
    }
    function walked(e) {
        if (!online || e.modifiers & ~Qt.KeypadModifier) return
        if (e.key === Qt.Key_Left) step(-1); else if (e.key === Qt.Key_Right) step(1)
        else if (e.key === Qt.Key_Up) mode === "indice" ? step(-idx.columns) : (mode = "indice")
        else if (e.key === Qt.Key_Down) { if (mode === "indice") step(idx.columns) }
        // Return asks; it only takes a picture once you have walked to one.
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (index > 0 && !soon.running && !Walls.searching) use(); else { soon.stop(); Walls.search(find.text); forceActiveFocus() } }
        else return
        e.accepted = true
    }
    Component.onCompleted: { if (!owned) Qt.callLater(enter); const i = Walls.items.findIndex(x => x.path === Walls.current); index = Math.max(0, i); show.start() }
    onItemChanged: { if (item?.path !== doomed) doomed = ""; show.restart() }
    Timer { id: show; interval: 130; onTriggered: { g.tone = null; if (!g.item) return; room.go(g.item); if (!g.online) { const it = g.item; Walls.preview(it.path, p => { if (g.item === it) g.tone = p }) } } }

    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onUpPressed: mode === "indice" ? step(-idx.columns) : (mode = "indice")
    Keys.onDownPressed: if (mode === "indice") step(idx.columns)
    Keys.onReturnPressed: online && !list.length ? Walls.again() : use()
    Keys.onPressed: e => {
        typed(e)
        if (e.accepted) return
        if (e.key === Qt.Key_F && item && owned) { Walls.toggleFavorite(item.path); e.accepted = true }
        else if (e.key === Qt.Key_Delete && !find.input.activeFocus && !tuning) { if (!e.isAutoRepeat) erase(index); e.accepted = true }
        else if (e.key === Qt.Key_Space) { mode = mode === "paseo" ? "indice" : "paseo"; e.accepted = true }
        else if (e.key === Qt.Key_Slash) { find.input.forceActiveFocus(); e.accepted = true }
        else if (e.key === Qt.Key_Escape && tuning) { tuning = false; e.accepted = true }
    }

    // New pages join the end without disturbing what is on screen.
    ScriptModel { id: far; values: g.online ? Walls.remote : []; objectProp: "id" }
    // The row is a ring that turns the short way round. More empty road than
    // pictures keeps the short way the right one: next always comes from the
    // right, however few there are or however fast the arrows go.
    ScriptModel { id: farRow; values: g.online ? g.road(Walls.remote) : []; objectProp: "id" }
    function road(l) { return l.length ? [...l, ...Array.from({ length: l.length + 8 }, (_, i) => ({ id: "hueco" + i, hole: true }))] : [] }

    // --- the room --------------------------------------------------------------------
    Item {
        id: room
        anchors.fill: parent
        opacity: Shell.shown ? 1 : 0
        scale: Shell.shown ? 1.0 : 1.04
        Behavior on opacity { NumberAnimation { duration: Motion.base } }
        Behavior on scale { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        property bool flip: false
        function go(it) { const next = flip ? pa : pb; next.reach = it.h > 0 ? Math.max(1, it.w / it.h * g.height / Math.max(1, g.width)) : 1; next.source = g.online ? (it.thumb ?? "") : Paths.url(it.path); flip = !flip }
        readonly property string scr: g.monitor || (Shell.screen?.name ?? "")
        component Wide: Photo { property real reach: 1; anchors.fill: parent; radius: 0; decode: Math.ceil(g.width * 1.08 * reach); centre: Walls.offsetFor(room.scr)
            transform: Translate { x: Theme.deep ? -Shell.pointer.x * 8 * g.k : 0; y: Theme.deep ? -Shell.pointer.y * 5 * g.k : 0 }
            anchors.margins: -10 * g.k
            property bool on: false
            opacity: on && ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.InOutQuad } } }
        Wide { id: pa; on: !room.flip; z: on ? 1 : 0 }
        Wide { id: pb; on: room.flip; z: on ? 1 : 0 }
        // Enough shade to read, only where there is text.
        Rectangle { z: 2; anchors.fill: parent; opacity: g.tuning ? 0.25 : 1; Behavior on opacity { NumberAnimation { duration: Motion.base } }
            gradient: Gradient { GradientStop { position: 0; color: Theme.alpha(Theme.abyss, 0.62) } GradientStop { position: 0.30; color: Theme.alpha(Theme.abyss, 0.26) } GradientStop { position: 0.55; color: Theme.alpha(Theme.abyss, 0.42) } GradientStop { position: 1; color: Theme.alpha(Theme.abyss, 0.94) } } }
        Rectangle { z: 2; anchors.fill: parent; opacity: g.tuning ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Motion.base } }
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.alpha(Theme.abyss, 0.62) } GradientStop { position: 0.55; color: "transparent" } } }
        Rectangle { z: 3; anchors.fill: parent; color: Theme.alpha(Theme.abyss, 0.72); opacity: g.mode === "indice" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.base } } }
    }
    MouseArea {
        anchors.fill: parent; enabled: g.tuning; cursorShape: Qt.SizeAllCursor
        property point from; property point base
        onPressed: e => { from = Qt.point(e.x, e.y); base = Walls.offsetFor(room.scr) }
        onPositionChanged: e => { if (pressed) Walls.patch(room.scr, { x: Math.max(0, Math.min(1, base.x - (e.x - from.x) / width * 1.6)), y: Math.max(0, Math.min(1, base.y - (e.y - from.y) / height * 1.6)) }) }
    }

    // --- shelves -------------------------------------------------------------------------
    Float {
        order: 1; depth: 0.4; travel: -18 * g.k
        x: g.mx; y: 48 * g.k; width: g.width - 2 * g.mx; height: 48 * g.k
        visible: !g.tuning
        Tabs {
            anchors.verticalCenter: parent.verticalCenter; x: -14 * g.k; boxed: false; fontSize: Type.lead
            options: [{ id: "todos", text: Lang.t("Todos") }, { id: "favoritos", text: Lang.t("Favoritos") }, ...Object.keys(Config.wallpaper.collections).map(c => ({ id: c, text: c })), ...(Live.ready ? [{ id: "wallpaper engine", text: "Wallpaper Engine" }] : []), ...(Config.wallpaper.online ? [{ id: "en línea", text: Lang.t("En línea") }] : [])]
            value: g.shelf; onPicked: id => g.shelf = id
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 12 * g.k
            Row {
                visible: g.owned; anchors.verticalCenter: parent.verticalCenter; spacing: 8 * g.k; rightPadding: 10 * g.k
                Repeater {
                    // Only the colours your library actually has.
                    model: [...new Set(Walls.items.map(i => g.bucket(i)))].sort()
                    Item {
                        required property int modelData
                        width: 28 * g.k; height: width; anchors.verticalCenter: parent?.verticalCenter
                        Rectangle { anchors.centerIn: parent; width: (g.hue === modelData ? 26 : 16) * g.k; height: width; radius: width / 2; color: modelData === 6 ? "#9a9a9a" : Qt.hsla(modelData / 6, 0.62, 0.66, 1); opacity: g.hue < 0 || g.hue === modelData ? 1 : 0.4
                            Behavior on width { NumberAnimation { duration: Motion.quick; easing.type: Easing.OutCubic } } }
                        Tap { anchors.fill: parent; onClicked: g.hue = g.hue === modelData ? -1 : modelData }
                    }
                }
            }
            Tabs { visible: g.online; anchors.verticalCenter: parent.verticalCenter; boxed: false
                options: [{ id: "111", text: Lang.t("Todo") }, { id: "100", text: "General" }, { id: "010", text: "Anime" }, { id: "001", text: Lang.t("Personas") }]; value: Config.wallpaper.onlineKind; onPicked: id => { Config.wallpaper.onlineKind = id; find.input.forceActiveFocus() } }
            Field { id: find; width: 260 * g.k; glyph: "search"; placeholder: g.online ? Lang.t("Buscar en Wallhaven") : g.live ? Lang.t("Buscar por nombre") : Lang.t("Buscar por nombre o carpeta")
                input.Keys.onPressed: e => g.walked(e)
                onEdited: t => { if (g.online) soon.restart(); else g.query = t }
                onAccepted: g.forceActiveFocus() }
            Button { glyph: g.mode === "paseo" ? "apps" : "layers"; text: g.mode === "paseo" ? Lang.t("Ver todos") : Lang.t("Paseo"); onClicked: g.mode = g.mode === "paseo" ? "indice" : "paseo" }
            Button { glyph: "plus"; text: Lang.t("Añadir"); onClicked: Shell.pick("images") }
        }
    }

    // Online: in what order and, for the toplist, since when.
    readonly property var orders: [{ id: "relevance", text: Lang.t("Relevancia") }, { id: "date_added", text: Lang.t("Últimos") }, { id: "toplist", text: "Toplist" }, { id: "hot", text: Lang.t("En alza") }, { id: "random", text: Lang.t("Al azar") }]
    readonly property string orderName: orders.find(o => o.id === Walls.order)?.text ?? ""
    Row {
        id: sieve
        z: 4; visible: g.online && !g.tuning
        x: g.mx - 14 * g.k; y: 106 * g.k; height: 36 * g.k; spacing: 10 * g.k
        component Sift: Tabs { size: 36 * g.k; anchors.verticalCenter: parent?.verticalCenter }
        // Chance again is another chance.
        Sift { options: g.orders; value: Walls.order; onPicked: id => { if (id === Walls.order) { if (id === "random") Walls.again() } else Config.wallpaper.onlineOrder = id; find.input.forceActiveFocus() } }
        Sift { visible: Walls.order === "toplist"; value: Config.wallpaper.onlineRange; onPicked: id => { Config.wallpaper.onlineRange = id; find.input.forceActiveFocus() }
            options: [{ id: "1d", text: Lang.t("Día") }, { id: "1w", text: Lang.t("Semana") }, { id: "1M", text: Lang.t("Mes") }, { id: "6M", text: Lang.t("6 meses") }, { id: "1y", text: Lang.t("Año") }] }
    }
    // What was asked and how it went, under the words themselves.
    Row {
        z: 4; visible: g.online && !g.tuning && (g.list.length > 0 || Walls.searching)
        anchors { right: parent.right; rightMargin: g.mx } y: 109 * g.k; height: 30 * g.k; spacing: 12 * g.k; layoutDirection: Qt.RightToLeft
        Txt { anchors.verticalCenter: parent.verticalCenter; tone: Walls.trouble ? 0 : 1; width: Math.min(implicitWidth, g.width - 2 * g.mx - sieve.width - 20 * g.k)
            text: Walls.trouble || (Walls.fetching ? Lang.t("Descargando en ") + Paths.pretty(Walls.downloads) : Walls.searching && !Walls.remoteTotal ? (Walls.asked ? Lang.t("Buscando «") + Walls.asked + Lang.t("»") : Lang.t("Buscando"))
                : !Walls.asked ? Walls.remoteTotal.toLocaleString(Lang.locale, "f", 0) + (Walls.remoteTotal === 1 ? Lang.t(" fondo") : Lang.t(" fondos"))
                : Walls.remoteTotal.toLocaleString(Lang.locale, "f", 0) + (Walls.remoteTotal === 1 ? Lang.t(" resultado de «") : Lang.t(" resultados de «")) + (Walls.sought.replace(/ \| /g, Lang.t(" o ")) || Walls.asked) + Lang.t("»")) }
        Button { anchors.verticalCenter: parent.verticalCenter; visible: Walls.translated && !Walls.trouble; kind: "plain"; size: 30 * g.k; text: Lang.t("Buscar «") + Walls.asked + Lang.t("» tal cual"); onClicked: Walls.search(Walls.asked, true) }
        Button { anchors.verticalCenter: parent.verticalCenter; visible: Walls.trouble !== "" && !Walls.fetching; kind: "plain"; size: 30 * g.k; text: Lang.t("Reintentar"); onClicked: Walls.again() }
    }

    // --- what you are looking at -------------------------------------------------------------
    Float {
        order: 2; depth: 0.3
        x: g.mx; y: g.height * 0.235; width: Math.min(900 * g.k, g.width * 0.55); height: info.height
        visible: g.mode === "paseo" && g.item !== null && !g.tuning
        Column {
            id: info
            width: parent.width; spacing: 16 * g.k
            Txt { text: { const n = String(g.online ? Walls.asked || g.orderName : g.item?.name ?? "").replace(/[-_]+/g, " "); return n ? n[0].toUpperCase() + n.slice(1) : "" } width: parent.width; size: Math.round((text.length > 22 ? 64 : 116) * g.k); weight: 620; font.letterSpacing: -size * 0.04; lineHeight: 0.9; maximumLineCount: 2; wrapMode: Text.WordWrap }
            Txt { size: Type.lead; tone: 1; width: parent.width
                text: !g.item ? "" : g.live ? ({ video: Lang.t("Vídeo"), web: Lang.t("Página web"), scene: Lang.t("Escena") })[g.item.kind] + "   ·   Wallpaper Engine" : g.item.w + " × " + g.item.h + (g.item.folder ? "   ·   " + (g.item.folder.startsWith(Paths.wallpapers) || g.item.folder.includes("/noctra/") ? Lang.t("Original de NOCTRA") : Paths.pretty(g.item.folder)) : "") + (g.item.path === Walls.current ? Lang.t("   ·   En uso") : "") }
            Row {
                visible: !g.online; height: 40 * g.k; spacing: 14 * g.k
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: -9 * g.k
                    Repeater {
                        model: g.tone ? [g.tone.tokens.accent, g.tone.tokens.second, g.tone.tokens.third, g.tone.tokens.overlay, g.tone.tokens.surface] : []
                        Rectangle { required property var modelData; width: 34 * g.k; height: width; radius: width / 2; color: modelData; border.width: 1; border.color: Theme.alpha(Theme.ink, 0.14) }
                    }
                }
                Txt { anchors.verticalCenter: parent.verticalCenter; text: g.tone ? Lang.t("La paleta que dará al sistema") : Lang.t("Leyendo sus colores"); tone: 2 }
            }
            Row {
                topPadding: 14 * g.k; spacing: 12 * g.k
                Button { readonly property bool used: g.live ? !!g.item && Live.of(room.scr)?.dir === g.item.dir : !g.online && g.item?.path === Walls.pathFor(room.scr)
                    kind: used ? "soft" : "solid"; glyph: used ? "check" : ""; size: 54 * g.k; fontSize: Type.lead; enabled: g.item !== null && Walls.fetching === ""
                    text: g.online ? (Walls.fetching ? Lang.t("Descargando") : Lang.t("Descargar y usar")) : used ? Lang.t("En uso") : g.monitor ? Lang.t("Usar en ") + g.monitor : Lang.t("Usar este fondo"); onClicked: g.use() }
                Button { visible: g.owned; size: 54 * g.k; glyph: g.item && Walls.isFavorite(g.item.path) ? "heartOn" : "heart"; onClicked: Walls.toggleFavorite(g.item.path) }
                Button { visible: g.owned; size: 54 * g.k; glyph: "folder"; text: Lang.t("Colección"); onClicked: shelves.open = !shelves.open }
                Button { visible: g.owned; size: 54 * g.k; glyph: "crop"; text: Lang.t("Encuadre"); onClicked: { if (g.item.path !== Walls.pathFor(room.scr)) Walls.apply(g.item.path, g.monitor); g.tuning = true } }
                Erase { visible: g.owned && Walls.erasable(g.item); size: 54 * g.k; of: g.item; at: g.index }
            }
            Tabs { visible: Quickshell.screens.length > 1; options: [{ id: "", text: Lang.t("Todas las pantallas") }, ...Quickshell.screens.map(s => ({ id: s.name, text: s.name }))]; value: g.monitor; onPicked: id => g.monitor = id }
        }
    }
    Pane {
        id: shelves
        property bool open: false
        visible: opacity > 0; opacity: open && g.mode === "paseo" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
        x: g.mx + 380 * g.k; y: g.height * 0.235 + info.height + 14 * g.k; width: 300 * g.k; height: sh.height + 32 * g.k; density: 0.86; z: 5
        MouseArea { anchors.fill: parent }
        Column {
            id: sh; x: 16 * g.k; y: 16 * g.k; width: parent.width - 32 * g.k; spacing: 4 * g.k
            Repeater {
                model: Object.keys(Config.wallpaper.collections)
                Item {
                    id: cr
                    required property string modelData
                    readonly property bool inside: g.item ? (Config.wallpaper.collections[modelData] ?? []).includes(g.item.path) : false
                    width: sh.width; height: 42 * g.k
                    Rectangle { anchors.fill: parent; radius: Theme.rSmall; color: ht.containsMouse ? Theme.washHover : "transparent" }
                    Txt { x: 14 * g.k; anchors.verticalCenter: parent.verticalCenter; text: cr.modelData; tone: cr.inside ? 0 : 1 }
                    Tap { id: ht; anchors.fill: parent; onClicked: Walls.setCollection(cr.modelData, g.item.path, !cr.inside) }
                    Glyph { visible: cr.inside; name: "check"; size: 18 * g.k; color: Theme.accent; anchors { right: parent.right; rightMargin: 44 * g.k; verticalCenter: parent.verticalCenter } }
                    Button { visible: ht.containsMouse || hot; glyph: "trash"; kind: "plain"; size: 34 * g.k; anchors { right: parent.right; rightMargin: 4 * g.k; verticalCenter: parent.verticalCenter } onClicked: { if (g.shelf === cr.modelData) g.shelf = "todos"; Walls.dropCollection(cr.modelData) } }
                }
            }
            Field { width: parent.width; placeholder: Lang.t("Nueva colección"); glyph: "plus"; onAccepted: t => { if (t.trim()) { Walls.setCollection(t.trim(), g.item.path, true); text = "" } } }
        }
    }

    // --- the walk ---------------------------------------------------------------------------------
    Float {
        order: 4; depth: 0.8; travel: 80 * g.k
        x: 0; width: g.width; height: 330 * g.k; y: g.height - height - 26 * g.k
        visible: g.mode === "paseo" && !g.tuning
        PathView {
            id: walk
            anchors.fill: parent
            model: g.online ? farRow : g.road(g.list)
            currentIndex: g.index
            onCurrentIndexChanged: if (g.fresh) return; else if (currentIndex >= g.list.length) Qt.callLater(end); else if (currentIndex !== g.index) g.index = currentIndex
            onMovementEnded: end()
            // Dragged past the last one or before the first: back to it.
            function end() {
                const n = g.list.length
                if (g.fresh || !n || currentIndex < n) return
                g.index = currentIndex - g.index <= g.index + count - currentIndex ? n - 1 : 0
                currentIndex = Qt.binding(() => g.index)
            }
            preferredHighlightBegin: 0.5; preferredHighlightEnd: 0.5; highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: Motion.slow; pathItemCount: 9; cacheItemCount: 2
            snapMode: PathView.SnapToItem; flickDeceleration: 900
            readonly property real cw: 392 * g.k
            path: Path {
                startX: walk.width * -0.10; startY: walk.height * 0.46
                PathAttribute { name: "tilt"; value: 46 } PathAttribute { name: "size"; value: 0.60 } PathAttribute { name: "dark"; value: 0.62 } PathAttribute { name: "lift"; value: 0 }
                PathLine { x: walk.width * 0.32; y: walk.height * 0.50 } PathPercent { value: 0.42 }
                PathAttribute { name: "tilt"; value: 34 } PathAttribute { name: "size"; value: 0.80 } PathAttribute { name: "dark"; value: 0.42 } PathAttribute { name: "lift"; value: 1 }
                PathLine { x: walk.width * 0.50; y: walk.height * 0.50 } PathPercent { value: 0.5 }
                PathAttribute { name: "tilt"; value: 0 } PathAttribute { name: "size"; value: 1.0 } PathAttribute { name: "dark"; value: 0 } PathAttribute { name: "lift"; value: 5 }
                PathLine { x: walk.width * 0.68; y: walk.height * 0.50 } PathPercent { value: 0.58 }
                PathAttribute { name: "tilt"; value: -34 } PathAttribute { name: "size"; value: 0.80 } PathAttribute { name: "dark"; value: 0.42 } PathAttribute { name: "lift"; value: 1 }
                PathLine { x: walk.width * 1.10; y: walk.height * 0.46 } PathPercent { value: 1 }
                PathAttribute { name: "tilt"; value: -46 } PathAttribute { name: "size"; value: 0.60 } PathAttribute { name: "dark"; value: 0.62 } PathAttribute { name: "lift"; value: 0 }
            }
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                width: walk.cw; height: width * 0.5625
                visible: !modelData.hole
                z: PathView.lift ?? 0
                scale: PathView.size ?? 1
                transform: Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 0; y: 1; z: 0 } angle: card.PathView.tilt ?? 0 }
                Photo { anchors.fill: parent; radius: Theme.r; source: card.modelData.hole ? "" : g.online ? card.modelData.thumb : Paths.url(card.modelData.thumb || card.modelData.path); decode: 640; dim: tp.containsMouse ? 0 : card.PathView.dark ?? 0
                    Behavior on dim { NumberAnimation { duration: Motion.quick } } }
                Glyph { visible: g.owned && Walls.isFavorite(card.modelData.path ?? ""); name: "heartOn"; size: 20 * g.k; anchors { right: parent.right; top: parent.top; margins: 16 * g.k } }
                Tap { id: tp; anchors.fill: parent; onClicked: card.PathView.isCurrentItem ? g.use() : g.index = card.index; onDoubleClicked: g.use() }
            }
        }
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; property real sum: 0; onWheel: e => { sum += e.angleDelta.y || -e.angleDelta.x; if (Math.abs(sum) >= 100) { g.step(sum > 0 ? -1 : 1); sum = 0 } } }
    }

    // --- everything at once ---------------------------------------------------------------------------
    Float {
        order: 1; depth: 0.3
        visible: g.mode === "indice" && !g.tuning
        x: g.mx; y: (g.online ? 158 : 124) * g.k; width: g.width - 2 * g.mx; height: g.height - y
        GridView {
            id: idx
            readonly property int columns: Math.max(2, Math.round(width / (420 * g.k)))
            anchors.fill: parent; clip: true; model: g.mode !== "indice" ? [] : g.online ? far : g.list
            cellWidth: Math.floor(width / columns); cellHeight: Math.round(cellWidth * 0.5625 + 8 * g.k)
            currentIndex: g.index; boundsBehavior: Flickable.StopAtBounds; bottomMargin: 40 * g.k
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            onContentYChanged: if (g.online && g.mode === "indice" && contentY > contentHeight - 2 * height) Walls.more()
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool on: index === g.index
                width: idx.cellWidth; height: idx.cellHeight
                Photo { anchors.fill: parent; anchors.margins: (cell.on ? 2 : 8) * g.k; radius: Theme.r; source: g.online ? cell.modelData.thumb : Paths.url(cell.modelData.thumb || cell.modelData.path); decode: 640; dim: cell.on || ch.containsMouse ? 0 : 0.28; zoom: ch.containsMouse ? 1.04 : 1; fade: cell.on || ch.containsMouse ? 0.75 : 0
                    Behavior on dim { NumberAnimation { duration: Motion.base } } Behavior on zoom { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } } Behavior on anchors.margins { NumberAnimation { duration: Motion.quick; easing.type: Easing.OutCubic } } }
                Txt { visible: cell.on || ch.containsMouse; text: cell.modelData.name ?? cell.modelData.w + " × " + cell.modelData.h; size: Type.lead; weight: 560; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 26 * g.k } }
                Tap { id: ch; anchors.fill: parent; onClicked: { g.index = cell.index; g.mode = "paseo" } onDoubleClicked: { g.index = cell.index; g.use() } }
                Erase { visible: g.owned && Walls.erasable(cell.modelData) && (cell.on || ch.containsMouse || hot || sure); size: 40 * g.k; of: cell.modelData; at: cell.index; anchors { right: parent.right; top: parent.top; margins: 18 * g.k }
                    Rectangle { z: -1; anchors.fill: parent; radius: height / 2; color: Theme.alpha(Theme.abyss, 0.6) } }
            }
        }
    }

    // --- framing ----------------------------------------------------------------------------------------
    Pane {
        visible: g.tuning
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 60 * g.k }
        width: fr.width + 48 * g.k; height: 84 * g.k; radius: height / 2; density: 0.8
        Row {
            id: fr; anchors.centerIn: parent; spacing: 18 * g.k
            Txt { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Arrastra la imagen"); tone: 1 }
            Tabs { options: [{ id: "cubrir", text: Lang.t("Cubrir") }, { id: "ajustar", text: Lang.t("Ajustar") }, { id: "centrar", text: Lang.t("Centrar") }, { id: "mosaico", text: Lang.t("Mosaico") }]; value: Walls.fitFor(room.scr)
                onPicked: id => { if (g.monitor) Walls.patch(g.monitor, { fit: id }); else Config.wallpaper.fit = id } }
            Button { text: Lang.t("Restablecer"); kind: "plain"; onClicked: Walls.patch(room.scr, { x: null, y: null, fit: null }) }
            Button { text: Lang.t("Listo"); kind: "solid"; onClicked: g.tuning = false }
        }
    }

    // --- nothing here ---------------------------------------------------------------------------------------
    Float {
        visible: g.list.length === 0 && !Walls.scanning
        order: 2; depth: 0.3; x: g.mx; y: g.height * 0.34; width: 900 * g.k; height: 200 * g.k
        Column {
            spacing: 14 * g.k
            Txt { text: g.shelf === "favoritos" ? Lang.t("Aún no hay favoritos") : g.live && !g.query ? (Live.looking && !Live.steam ? Lang.t("Buscando") : Live.steam === "no" ? Lang.t("No encuentro Steam") : Live.steam === "sin" ? Lang.t("Falta Wallpaper Engine") : Lang.t("Aún no hay fondos")) : g.online ? (Walls.searching ? Lang.t("Buscando") : Walls.remoteState || Lang.t("Escribe para buscar")) : Lang.t("Nada con ese nombre"); size: Type.display1; weight: 600 }
            Txt { text: g.shelf === "favoritos" ? Lang.t("Pulsa F sobre un fondo para guardarlo aquí.") : g.live && !g.query ? (Live.steam === "no" ? Lang.t("Si está en otra carpeta, elígela en Ajustes, Fondos.") : Live.steam === "sin" ? Lang.t("Instálalo en Steam: sus fondos aparecerán aquí.") : Lang.t("Suscríbete a alguno desde Wallpaper Engine en Steam y aparecerá aquí.")) : g.online ? (Walls.trouble ? Lang.t("Pulsa Intro para reintentarlo.") : Walls.remoteState && !Walls.searching ? Lang.t("Prueba con menos palabras o con otra categoría.") : Lang.t("Los resultados llegan de wallhaven.cc, solo contenido apto.")) : Lang.t("Prueba otra búsqueda o añade imágenes."); size: Type.lead; tone: 1 }
        }
    }
}
