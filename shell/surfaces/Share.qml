import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.design
import qs.services
import qs.components

// What an application may see: a screen, a window, a desktop or an area. OBS, a
// browser or a call asks Hyprland's portal, which asks here (noctrad share).
PanelWindow {
    id: w
    readonly property real k: Theme.k
    property var queue: []
    readonly property var ask: queue[0] ?? null
    property bool busy: false                   // a question is being answered, lit or not yet
    property bool lit: false
    property bool away: false                   // drawing an area: the sheet leaves the screen to it
    readonly property bool clear: veil.opacity <= 0.004
    // The screens are photographed before anything of ours is over them, so the
    // next question waits for the last one to be gone.
    readonly property bool due: ask !== null && !busy && clear && !Shell.locked
    onDueChanged: if (due) Qt.callLater(begin)

    property ShellScreen where: null
    screen: where ?? Quickshell.screens[0] ?? null
    visible: (busy && !away) || !clear
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-compartir"
    WlrLayershell.keyboardFocus: busy && !away && !Shell.signing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    Binding { target: Shell; property: "sharing"; value: w.busy }
    onVisibleChanged: if (!visible && !away) { stock = ({}); met = ({}) }        // and with them, every frame they hold

    // --- what there is ------------------------------------------------------------------------
    property string kind: "pantalla"
    property var stock: ({})                    // kind -> [{ title, note, icon, source, answer }]
    property var met: ({})                      // kinds already looked at: nothing is captured before
    property int cursor: -1
    property bool keep: false
    property int seen: 0
    property bool late: false                   // the sheet came out before every screen was in
    readonly property var kinds: [{ id: "pantalla", text: Lang.t("Pantalla") }, { id: "ventana", text: Lang.t("Ventana") }, ...(ask?.workspaces.length ? [{ id: "escritorio", text: Lang.t("Escritorio") }] : []), { id: "sector", text: Lang.t("Sector") }]
    readonly property var items: stock[kind] ?? []
    readonly property bool ready: kind === "sector" || (items[cursor] ?? null) !== null

    Connections {
        target: Engine
        function onEvent(name, data) {
            if (name === "share.ask") w.queue = [...w.queue, data]
            else if (name === "share.gone") { const first = w.ask?.id === data; w.queue = w.queue.filter(a => a.id !== data); if (first && w.busy) w.leave() }
        }
        // The questions lived in the engine; if it falls, they fall with it.
        function onOnlineChanged() { if (!Engine.online) { w.queue = []; if (w.busy) w.leave() } }
    }
    function entry(app) { return DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(app) : null }
    function toplevel(v) {
        const h = v.address ? Hyprland.toplevels.values.find(t => t.address === v.address) : null
        // The portal swaps quotes and the like for spaces.
        const plain = s => String(s ?? "").replace(/['"$`]/g, " ")
        return h?.wayland ?? ToplevelManager.toplevels.values.find(t => plain(t.appId) === v.app && plain(t.title) === v.title) ?? null
    }
    function begin() {
        if (!due) return
        const screens = Quickshell.screens
        where = Shell.focusedScreen()
        busy = true; away = false; keep = ask.token; seen = 0; late = false; kind = "pantalla"
        stock = {
            pantalla: [...screens].map(s => ({ title: /^(unknown|0x0*)?$/i.test(s.model) ? s.name : s.model, note: s.name, source: s, answer: "screen:" + s.name })),
            ventana: ask.windows.map(v => { const e = entry(v.app); return { title: v.title || e?.name || v.app, note: e?.name ?? v.app, entry: e ?? { name: v.app || "?" }, source: toplevel(v), answer: "window:" + v.id } }),
            escritorio: ask.workspaces.map(v => ({ title: Lang.t("Escritorio %1", v.name), note: v.screens.join(", "), name: v.name, answer: "workspace-id:" + v.id,
                apps: (Hyprland.workspaces.values.find(x => x.name === v.name)?.toplevels.values ?? []).map(t => entry(t.wayland?.appId ?? "") ?? { name: t.wayland?.appId || "?" }) }))
        }
        met = { pantalla: true }
        cursor = Math.max(0, stock.pantalla.findIndex(i => i.source === where))
        hold.restart()
        Qt.callLater(() => lap.forceActiveFocus())
    }
    // A frame arrives within a couple of refreshes. Whatever happens, nobody waits longer than this.
    Timer { id: hold; interval: 160; onTriggered: w.light() }
    function light() { hold.stop(); if (!busy || away) return; late = seen < Quickshell.screens.length; lit = true }
    function arrived() { if (++seen >= Quickshell.screens.length) light() }

    function turn(id) {
        if (id === kind || !kinds.some(x => x.id === id)) return
        met = Object.assign({}, met, { [id]: true }); kind = id
        cursor = id === "pantalla" ? Math.max(0, items.findIndex(i => i.source === where)) : items.length === 1 ? 0 : -1
        lap.forceActiveFocus()
    }
    function step(d) { const i = kinds.findIndex(x => x.id === kind); turn(kinds[(i + d + kinds.length) % kinds.length].id) }
    function leave() { hold.stop(); lit = false; away = false; busy = false; if (Shots.lent) Shots.cancel() }
    function answer(selection) {
        if (!busy || !ask) return
        Engine.call("share.answer", { id: ask.id, selection: selection ? (keep ? "r/" : "/") + selection : "" })
        queue = queue.slice(1)
        leave()
    }
    function accept() {
        if (!busy || !lit || !ready) return
        if (kind === "sector") { lit = false; away = true; draw.restart() }
        else answer(items[cursor].answer)
    }
    // The screens are frozen for the drawing once the sheet is out of the picture.
    Timer { id: draw; interval: Motion.quick + 40
        onTriggered: Shots.borrow((name, area) => { if (!w.busy) return; if (name) w.answer("region:" + name + "@" + [area.x, area.y, area.width, area.height].map(Math.round).join(",")); else { w.away = false; w.lit = true; Qt.callLater(() => lap.forceActiveFocus()) } }) }

    // --- the room ---------------------------------------------------------------------------------
    Rectangle { id: veil; anchors.fill: parent; color: Theme.abyss; opacity: w.lit ? 0.58 : 0; Behavior on opacity { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick } } }
    MouseArea { anchors.fill: parent; onClicked: w.answer("") }

    Pane {
        id: sheet
        width: Math.min(w.width - 96 * w.k, 1060 * w.k); height: Math.min(w.height - 96 * w.k, 660 * w.k)
        anchors.centerIn: parent; anchors.verticalCenterOffset: (1 - o) * 26 * w.k
        radius: Theme.rLarge; density: Math.max(0.86, Config.ui.density); glow: 0.16; depth: 60 * w.k; shade: 0.6
        property real o: w.lit ? 1 : 0
        opacity: o; scale: 0.975 + 0.025 * o
        Behavior on o { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: w.lit ? Motion.settle : Motion.leave } }
        MouseArea { anchors.fill: parent }

        FocusScope {
            anchors { fill: parent; leftMargin: 34 * w.k; rightMargin: 34 * w.k; topMargin: 30 * w.k; bottomMargin: 28 * w.k }
            focus: true
            Item { id: lap; focus: true }
            Keys.onEscapePressed: w.answer("")
            Keys.onPressed: e => {
                const cols = hall.cols(w.items.length), d = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -cols, [Qt.Key_Down]: cols }[e.key]
                e.accepted = true
                if (e.key === Qt.Key_Tab) w.step(1)
                else if (e.key === Qt.Key_Backtab) w.step(-1)
                else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_4) w.turn(w.kinds[e.key - Qt.Key_1]?.id)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.accept()
                else if (e.key === Qt.Key_Space) w.keep = !w.keep
                else if (d && w.items.length) w.cursor = w.cursor < 0 ? 0 : Math.max(0, Math.min(w.items.length - 1, w.cursor + d))
                else e.accepted = false
            }

            Txt { id: head; height: Theme.control; text: Lang.t("¿Qué quieres compartir?"); size: Type.title; width: parent.width - tabs.width - 20 * w.k }
            Tabs { id: tabs; anchors.right: parent.right; options: w.kinds; value: w.kind; onPicked: id => w.turn(id) }

            Item {
                id: hall
                anchors { top: head.bottom; topMargin: 20 * w.k; bottom: foot.top; bottomMargin: 18 * w.k; left: parent.left; right: parent.right }
                function cols(n) { return Math.max(1, Math.min(3, n)) }

                component Shelf: GridView {
                    id: shelf
                    property string of
                    readonly property bool here: w.kind === of
                    readonly property int cols: hall.cols(count)
                    readonly property real words: 58 * w.k
                    readonly property int rows: Math.ceil(count / cols)
                    // One or two fill the hall; from there on, two rows in sight and the rest below.
                    cellHeight: Math.floor(Math.min(hall.height / Math.min(2, Math.max(1, rows)), (hall.width / cols) * 0.5625 + words))
                    cellWidth: Math.floor(Math.min(hall.width / cols, (cellHeight - words) / 0.5625 + 16 * w.k))
                    width: cellWidth * cols; height: hall.height; anchors.horizontalCenter: parent?.horizontalCenter
                    topMargin: Math.max(0, (hall.height - rows * cellHeight) / 2)
                    boundsBehavior: Flickable.StopAtBounds; clip: contentHeight > height; cacheBuffer: 4000 * w.k; reuseItems: false; interactive: contentHeight > height
                    model: w.met[of] ? w.stock[of] ?? [] : []
                    property real r: here ? 1 : 0
                    Behavior on r { NumberAnimation { duration: shelf.here ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: shelf.here ? Motion.settle : Motion.leave } }
                    opacity: r; visible: r > 0.01; enabled: here
                    Connections { target: w; function onCursorChanged() { if (shelf.here && w.cursor >= 0) shelf.positionViewAtIndex(w.cursor, GridView.Contain) } }
                    delegate: Card { shelf: GridView.view }
                }
                component Card: Item {
                    id: c
                    required property var modelData
                    required property int index
                    property var shelf
                    readonly property bool on: (shelf?.here ?? false) && w.cursor === index
                    readonly property bool screen_: shelf?.of === "pantalla"
                    property bool got: false
                    width: shelf?.cellWidth ?? 0; height: shelf?.cellHeight ?? 0
                    // Each one a moment after the one before, from below and without bouncing.
                    property real r: w.lit && (shelf?.here ?? false) ? 1 : 0
                    Behavior on r { SequentialAnimation { PauseAnimation { duration: c.r < 0.5 && w.lit ? Math.min(c.index, 8) * Motion.step : 0 } NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } }
                    opacity: r; transform: Translate { y: (1 - c.r) * 18 * w.k }
                    Rectangle { anchors { fill: parent; margins: 4 * w.k } radius: Theme.r * 0.8; color: c.on ? Theme.alpha(Theme.accent, 0.24) : tap.containsMouse ? Theme.wash : Theme.alpha(Theme.ink, 0); Behavior on color { ColorAnimation { duration: Motion.quick } } }
                    Item {
                        id: face
                        x: 14 * w.k; y: 14 * w.k; width: parent.width - 28 * w.k; height: parent.height - (shelf?.words ?? 0) - 10 * w.k
                        scale: tap.pressed ? 0.98 : 1; Behavior on scale { NumberAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                        ClippingRectangle {
                            anchors.centerIn: parent; radius: Theme.rSmall; color: "transparent"
                            width: Math.round(view.implicitWidth); height: Math.round(view.implicitHeight)
                            opacity: view.hasContent ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.quick } }
                            ScreencopyView {
                                id: view
                                anchors.fill: parent; constraintSize: Qt.size(face.width, face.height)
                                captureSource: c.screen_ && w.late && !c.got ? null : c.modelData.source ?? null
                                // Only what is being looked at moves. A screen never does: it would show this very sheet.
                                live: !c.screen_ && w.lit && (c.on || tap.containsMouse)
                                onHasContentChanged: if (hasContent && c.screen_ && !c.got) { c.got = true; w.arrived() }
                            }
                        }
                        // Not every window lets itself be seen: then, its icon.
                        Rectangle {
                            anchors.fill: parent; radius: Theme.rSmall; color: Theme.wash; visible: !view.hasContent
                            AppIcon { visible: !!c.modelData.entry; anchors.centerIn: parent; size: Math.min(72 * w.k, parent.height * 0.6); entry: c.modelData.entry ?? null }
                            Glyph { visible: c.screen_; anchors.centerIn: parent; name: "monitor"; size: 48 * w.k; color: Theme.inkMute }
                            Column {
                                visible: c.modelData.name !== undefined; anchors.centerIn: parent; spacing: 12 * w.k; width: parent.width - 24 * w.k
                                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: c.modelData.name ?? ""; size: Type.head }
                                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8 * w.k; Repeater { model: (c.modelData.apps ?? []).slice(0, 5); AppIcon { required property var modelData; entry: modelData; size: 26 * w.k } } }
                            }
                        }
                    }
                    Row {
                        anchors { top: face.bottom; topMargin: 8 * w.k; horizontalCenter: parent.horizontalCenter } spacing: 9 * w.k; height: 36 * w.k
                        AppIcon { id: ic; visible: !!c.modelData.entry && view.hasContent; size: 24 * w.k; entry: c.modelData.entry ?? null; anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property real room: c.width - 32 * w.k - (ic.visible ? 33 * w.k : 0)
                            Txt { text: c.modelData.title; width: Math.min(implicitWidth, parent.room); weight: c.on ? 580 : 500; tone: c.on ? 0 : 1; anchors.horizontalCenter: ic.visible ? undefined : parent.horizontalCenter }
                            Txt { visible: text !== "" && text !== c.modelData.title; size: Type.caption; tone: 2; width: Math.min(implicitWidth, parent.room); anchors.horizontalCenter: ic.visible ? undefined : parent.horizontalCenter
                                text: [c.modelData.note, c.screen_ && view.hasContent ? view.sourceSize.width + " × " + view.sourceSize.height : ""].filter(s => s && s !== c.modelData.title).join("  ·  ") }
                        }
                    }
                    Tap { id: tap; anchors.fill: parent; onClicked: { w.cursor = c.index; lap.forceActiveFocus() } onDoubleClicked: { w.cursor = c.index; w.accept() } }
                }

                Shelf { of: "pantalla" }
                Shelf { of: "ventana" }
                Shelf { of: "escritorio" }
                Column {
                    readonly property bool on: w.kind === "sector"
                    anchors.centerIn: parent; spacing: 8 * w.k; width: parent.width * 0.6; opacity: on ? 1 : 0; visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: Motion.quick } }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; name: "crop"; size: 56 * w.k; color: Theme.inkSoft }
                    Item { width: 1; height: 6 * w.k }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; size: Type.lead; text: Lang.t("Solo se verá el rectángulo que dibujes") }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; tone: 2; wrapMode: Text.Wrap; text: Lang.t("Sirve en cualquiera de tus pantallas, y se queda ahí aunque cambies de ventana.") }
                }
                Txt { anchors.centerIn: parent; size: Type.lead; tone: 1; visible: w.lit && w.kind !== "sector" && w.items.length === 0; text: Lang.t("No hay ventanas abiertas") }
            }

            Item {
                id: foot
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: Theme.control
                Row {
                    spacing: 14 * w.k; height: parent.height
                    Switch { anchors.verticalCenter: parent.verticalCenter; activeFocusOnTab: false; checked: w.keep; onToggled: v => w.keep = v }
                    Column { anchors.verticalCenter: parent.verticalCenter
                        Txt { text: Lang.t("No volver a preguntar") }
                        Txt { size: Type.caption; tone: 2; text: Lang.t("Esta aplicación podrá verlo otra vez sin pedirlo") } }
                }
                Row {
                    anchors.right: parent.right; spacing: 8 * w.k
                    Button { text: Lang.t("Cancelar"); activeFocusOnTab: false; onClicked: w.answer("") }
                    Button { kind: "solid"; activeFocusOnTab: false; enabled: w.ready; text: w.kind === "sector" ? Lang.t("Dibujar") : Lang.t("Compartir"); onClicked: w.accept() }
                }
            }
        }
    }
}
