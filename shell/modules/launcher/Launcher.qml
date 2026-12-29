import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Aplicaciones": what you type is the headline. The answers line up under it
// and the chosen one stands beside them, with the things it can do.
FocusScope {
    id: l
    readonly property real presence: 0.5
    readonly property real cover: 0.96
    readonly property real k: Theme.k
    readonly property real mx: Math.max(72 * k, width * 0.11)
    readonly property real top_: height * 0.15
    readonly property bool keysOnly: Config.launcher.keysOnly
    property int index: 0
    property int deed: -1                  // -1 opens it; 0.. one of its own actions
    readonly property var pick: hits[index] ?? null
    readonly property var deeds: pick?.app?.actions ?? []
    Component.onCompleted: { ask.text = Shell.seed; Shell.seed = ""; ask.forceActiveFocus() }

    function norm(s) { return String(s ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }
    readonly property var library: [
        ...DesktopEntries.applications.values.filter(a => !a.noDisplay).map(a => ({ app: a, name: a.name, hint: a.comment || a.genericName, words: norm(a.genericName + " " + a.keywords.join(" ") + " " + a.comment), uses: Config.launcher.uses[a.id] ?? 0 })),
        ...Object.keys(Shell.modules).filter(m => m !== "launcher").map(m => ({ module: m, name: Shell.modules[m].title, hint: "NOCTRA", glyph: Shell.modules[m].glyph, words: "", uses: 0 })),
        ...Shell.pages.map(p => ({ page: p.id, name: p.text, hint: Lang.t("Ajustes"), glyph: "sliders", words: norm(p.words), uses: 0 }))
    ].map(x => Object.assign(x, { key: norm(x.name) }))
    readonly property var hits: {
        const q = norm(ask.text).trim(), by = (a, b) => b.uses - a.uses || a.name.localeCompare(b.name)
        if (!q) return library.filter(x => x.app).sort(by)
        const rank = x => (x.key.startsWith(q) ? 0 : x.key.split(/\s+/).some(w => w.startsWith(q)) ? 1 : x.key.includes(q) ? 2 : x.words.includes(q) ? 4 : 9) + (x.app ? 0 : 0.5)
        return library.map(x => ({ x: x, r: rank(x) })).filter(o => o.r < 9).sort((a, b) => a.r - b.r || by(a.x, b.x)).slice(0, 40).map(o => o.x)
    }
    onHitsChanged: { index = 0; deed = -1; list.positionViewAtBeginning() }
    onIndexChanged: deed = -1
    function step(d) { index = Math.max(0, Math.min(hits.length - 1, index + d)) }
    function go(x, n) {
        if (!x) return
        if (x.module) { Shell.open(x.module); return }
        if (x.page) { Shell.open("settings", { page: x.page }); return }
        if (n >= 0) Shell.run(x.app.actions[n].command, x.app.workingDirectory); else Shell.launch(x.app)
        Shell.close()
    }

    // --- the headline ---------------------------------------------------------------
    Float {
        order: 0; depth: 0.35
        x: l.mx; y: l.top_; width: l.width - 2 * l.mx; height: 104 * l.k
        TextInput {
            id: ask
            anchors.fill: parent; clip: true; focus: true; verticalAlignment: TextInput.AlignVCenter
            font.family: Type.text; font.pixelSize: Type.display1; font.weight: 600; font.letterSpacing: -Type.display1 * 0.035
            color: Theme.ink; selectionColor: Theme.alpha(Theme.accent, 0.4); selectedTextColor: Theme.ink
            cursorDelegate: Rectangle { width: Math.max(2, 3 * l.k); radius: width / 2; color: Theme.accent; }
            Txt { visible: ask.text === "" && !ask.preeditText; anchors.verticalCenter: parent.verticalCenter; x: 14 * l.k; text: Lang.t("Qué quieres abrir"); size: Type.display1; weight: 600; color: Theme.alpha(Theme.ink, 0.22) }
            Keys.onDownPressed: l.step(1)
            Keys.onUpPressed: l.step(-1)
            Keys.onTabPressed: l.deed = l.deed + 1 >= l.deeds.length ? -1 : l.deed + 1
            Keys.onBacktabPressed: l.deed = l.deed < 0 ? l.deeds.length - 1 : l.deed - 1
            Keys.onReturnPressed: l.go(l.pick, l.deed)
            Keys.onEnterPressed: l.go(l.pick, l.deed)
            Keys.onEscapePressed: e => { if (text) text = ""; else e.accepted = false }
        }
    }

    // --- the answers -------------------------------------------------------------------
    Float {
        id: answers
        order: 1; depth: 0.5
        x: l.mx - 18 * l.k; y: l.top_ + 132 * l.k; width: Math.min(720 * l.k, l.width * 0.42); height: l.height - y - 56 * l.k
        Txt { visible: ask.text !== "" && l.hits.length === 0; x: 18 * l.k; y: 12 * l.k; text: Lang.t("Nada se llama así"); size: Type.title; tone: 2 }
        ListView {
            id: list
            anchors.fill: parent; clip: true; model: l.hits.length; currentIndex: l.index; boundsBehavior: Flickable.StopAtBounds; interactive: !l.keysOnly
            highlightMoveDuration: Motion.base; highlightMoveVelocity: -1; highlightResizeDuration: 0
            highlight: Rectangle { radius: Theme.r; color: Theme.washPress }
            delegate: Item {
                id: row
                required property int index
                readonly property var q: l.hits[index] ?? ({ name: "" })
                readonly property bool on: index === l.index
                width: list.width; height: 66 * l.k
                AppIcon { id: ic; visible: !!row.q.app; entry: row.q.app; size: 36 * l.k; x: 18 * l.k; anchors.verticalCenter: parent.verticalCenter }
                Glyph { visible: !row.q.app; name: row.q.glyph ?? ""; size: 26 * l.k; x: 23 * l.k; anchors.verticalCenter: parent.verticalCenter; color: row.on ? Theme.accent : Theme.inkMute }
                Txt { id: nm; anchors { left: ic.right; leftMargin: 20 * l.k; verticalCenter: parent.verticalCenter } text: row.q.name; size: Type.title; weight: row.on ? 580 : 480; tone: row.on ? 0 : 1; width: Math.min(implicitWidth, row.width - 200 * l.k) }
                Txt { visible: !row.q.app; anchors { left: nm.right; leftMargin: 14 * l.k; baseline: nm.baseline } text: row.q.hint ?? ""; tone: 2 }
                // Hover follows a moving pointer only, or the list would fight the arrows.
                // With keysOnly it still takes the click, or the stage behind would close.
                MouseArea { anchors.fill: parent; hoverEnabled: !l.keysOnly; cursorShape: l.keysOnly ? Qt.ArrowCursor : Qt.PointingHandCursor; onPositionChanged: if (!l.keysOnly) l.index = row.index; onClicked: if (!l.keysOnly) l.go(row.q, -1) }
            }
        }
    }

    // --- the chosen one -----------------------------------------------------------------------
    Float {
        id: chosen
        visible: l.pick !== null
        order: 3; depth: 0.9
        x: l.width * 0.60; y: answers.y; width: l.width - x - l.mx; height: answers.height
        Column {
            id: cc
            width: parent.width; spacing: 22 * l.k
            opacity: swap.r; transform: Translate { x: (1 - swap.r) * 26 * l.k }
            Pane {
                width: 232 * l.k; height: width; radius: Theme.rLarge; density: 0.5; glow: 0.18; shade: 0.35
                AppIcon { visible: !!l.pick?.app; anchors.centerIn: parent; entry: l.pick?.app; size: 136 * l.k }
                Glyph { visible: !l.pick?.app; anchors.centerIn: parent; name: l.pick?.glyph ?? ""; size: 96 * l.k; color: Theme.accent }
            }
            Txt { text: l.pick?.hint ?? ""; visible: text !== ""; size: Type.lead; tone: 1; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight }
            Flow {
                width: parent.width; spacing: 10 * l.k
                Button { text: Lang.t("Abrir"); kind: l.deed < 0 ? "solid" : "soft"; onClicked: l.go(l.pick, -1) }
                Repeater { model: l.deeds.length; Button { required property int index; text: l.deeds[index]?.name ?? ""; kind: l.deed === index ? "solid" : "soft"; onClicked: l.go(l.pick, index) } }
            }
            Txt { visible: l.deeds.length > 0; text: Lang.t("Tab recorre sus acciones"); size: Type.caption; tone: 2 }
        }
        QtObject { id: swap; property real r: 1 }
        NumberAnimation { id: arrive; target: swap; property: "r"; from: 0; to: 1; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
        Connections { target: l; function onPickChanged() { arrive.restart() } }
    }
}
