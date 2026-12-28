import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Portapapeles": you type and what you copied answers. Each kind of thing
// looks like itself; the chosen one is shown whole at the side.
FocusScope {
    id: p
    readonly property real presence: 0.38
    readonly property real cover: 0.97
    readonly property real k: Theme.k
    readonly property real mx: Math.max(56 * k, width * 0.055)
    property string kind: "todo"
    property string sel: ""
    function codeish(t) { return /[{};]\s*$|^\s*(import|from|def|fn|let|const|var|class|#include|function|export|sudo|git|cd|<\w+)\b|=>|\)\s*\{|^\s*[$#] /m.test(t) }
    function kindOf(i) { return i.kind === "text" && codeish(i.preview) ? "code" : i.kind }
    readonly property var names: ({ text: Lang.t("Texto"), link: Lang.t("Enlace"), color: "Color", image: Lang.t("Imagen"), code: Lang.t("Código") })
    function from(app) { return app === "Captura" ? Lang.t("Captura") : app }      // what the engine calls its own screenshots
    readonly property var found: { const q = input.text.trim().toLowerCase(); return Clips.items.filter(i => (kind === "todo" || (kind === "fijado" ? i.pinned : kindOf(i) === kind)) && (!q || (i.preview ?? "").toLowerCase().includes(q) || (i.app ?? "").toLowerCase().includes(q) || names[kindOf(i)].toLowerCase().includes(q))) }
    readonly property var it: found.find(i => i.id === sel) ?? found[0] ?? null
    function use(i) { if (!i) return; Clips.copy(i.id); Shell.close() }
    function move(n) { const i = found.findIndex(x => x.id === it?.id); if (found.length) { sel = found[Math.max(0, Math.min(found.length - 1, i + n))].id; wall.reveal(sel) } }
    function when(t) { const s = (Clock.now.getTime() - t) / 1000; return s < 60 ? Lang.t("ahora mismo") : s < 3600 ? Lang.t("hace %1 min", Math.floor(s / 60)) : s < 86400 ? Lang.t("hace %1 h", Math.floor(s / 3600)) : Lang.day(new Date(t)) }

    // --- the question ---------------------------------------------------------------------------------
    Float {
        order: 0; depth: 0.4; x: p.mx; y: 48 * p.k; width: p.width - 2 * p.mx; height: 92 * p.k
        TextInput {
            id: input
            width: parent.width - 420 * p.k; focus: true; clip: true; color: Theme.ink; selectionColor: Theme.accentDeep; selectedTextColor: Theme.ink
            font { family: Type.text; pixelSize: Type.display1; weight: 560; letterSpacing: -Type.display1 * 0.035 }
            renderType: Text.CurveRendering
            cursorDelegate: Item { width: 3 * p.k; Rectangle { width: parent.width; height: Type.display1; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 3 * p.k; radius: 2; color: Theme.accent } visible: input.activeFocus; SequentialAnimation on opacity { running: input.activeFocus && !Motion.still; loops: Animation.Infinite; PauseAnimation { duration: 600 } NumberAnimation { to: 0; duration: 180 } PauseAnimation { duration: 320 } NumberAnimation { to: 1; duration: 180 } } }
            onTextChanged: { p.sel = ""; wall.contentY = 0 }
            Keys.onPressed: e => {
                const c = e.modifiers & Qt.ControlModifier
                e.accepted = true
                if (e.key === Qt.Key_Down) p.move(wall.cols)
                else if (e.key === Qt.Key_Up) p.move(-wall.cols)
                else if (e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && cursorPosition === text.length)) p.move(1)
                else if (e.key === Qt.Key_Backtab || (e.key === Qt.Key_Left && cursorPosition === 0)) p.move(-1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) p.use(p.it)
                else if (e.key === Qt.Key_Delete && p.it) { const n = p.found[p.found.findIndex(x => x.id === p.it.id) + 1]; Clips.remove(p.it.id); p.sel = n?.id ?? "" }
                else if (c && (e.key === Qt.Key_D || e.key === Qt.Key_F) && p.it) Clips.pin(p.it.id, !p.it.pinned)
                else e.accepted = false
            }
            Txt { visible: input.text === ""; text: Lang.t("Lo que copiaste"); size: Type.display1; weight: 560; font.letterSpacing: input.font.letterSpacing; color: Theme.alpha(Theme.ink, 0.26); renderType: Text.CurveRendering; anchors.verticalCenter: parent.verticalCenter; x: 3 * p.k }
        }
    }
    Float {
        order: 1; depth: 0.3; x: p.mx; y: 176 * p.k; width: p.width - 2 * p.mx; height: Theme.control
        readonly property var has: { const s = new Set(Clips.items.map(p.kindOf)); return [{ id: "todo", text: Lang.t("Todo") }, ...["text", "link", "code", "color", "image"].filter(k => s.has(k)).map(k => ({ id: k, text: ({ text: Lang.t("Textos"), link: Lang.t("Enlaces"), code: Lang.t("Código"), color: Lang.t("Colores"), image: Lang.t("Imágenes") })[k] })), ...(Clips.pinned.length ? [{ id: "fijado", text: Lang.t("Fijados") }] : [])] }
        Tabs { visible: Clips.items.length > 0; options: parent.has; value: p.kind; onPicked: v => { p.kind = v; input.forceActiveFocus() } }
        Row { anchors.right: parent.right; spacing: 6 * p.k
            Txt { anchors.verticalCenter: parent.verticalCenter; rightPadding: 14 * p.k; tone: 2; size: Type.caption
                text: Clips.skipped && Clock.now.getTime() - Clips.skipped.at < 120000 ? Lang.t("Algo no se guardó: ") + ({ secret: Lang.t("venía de un gestor de contraseñas"), pattern: Lang.t("parecía una clave"), app: Lang.t("su aplicación está excluida") })[Clips.skipped.reason] : Config.clipboard.persist ? Lang.t("Se conserva entre sesiones") : Lang.t("Solo en memoria") }
            Button { visible: Clips.items.length > 0; text: Lang.t("Vaciar"); kind: "plain"; onClicked: Clips.clear(false) }
            Button { glyph: "sliders"; kind: "plain"; onClicked: Shell.open("settings", { page: "portapapeles" }) } }
    }

    // --- everything, as itself ----------------------------------------------------------------------------
    Flickable {
        id: wall
        readonly property int cols: Math.max(2, Math.round((width) / (290 * p.k)))
        readonly property real gap: 16 * p.k
        readonly property real cw: (width - (cols - 1) * gap) / cols
        x: p.mx; y: 250 * p.k; width: p.width - p.mx * 2 - side.width - 48 * p.k; height: p.height - y
        contentHeight: plan.h + 60 * p.k; clip: true; boundsBehavior: Flickable.DragOverBounds
        leftMargin: 0
        // Masonry: every card goes to the shortest column, so order still reads top-left first.
        readonly property var plan: {
            const y = Array(cols).fill(0), o = {}
            for (const i of p.found) {
                let c = 0; for (let j = 1; j < cols; j++) if (y[j] < y[c] - 1) c = j
                const kd = p.kindOf(i), t = i.preview ?? ""
                const h = kd === "image" ? Math.max(120 * p.k, Math.min(360 * p.k, cw * (i.h || 1) / (i.w || 1))) : kd === "color" ? 150 * p.k : kd === "link" ? 138 * p.k
                    : t.length < 42 ? 132 * p.k : (84 + Math.min(kd === "code" ? 9 : 7, Math.max(2, t.split("\n").reduce((s, l) => s + Math.ceil((l.length || 1) / (kd === "code" ? 27 : 32)), 0))) * 22) * p.k
                o[i.id] = { x: c * (cw + gap), y: y[c], h: h }
                y[c] += h + gap
            }
            return { at: o, h: Math.max(...y, 0) }
        }
        // Making a card costs more than showing it. Those in sight and the next ones come
        // first; the others follow a few at a time once everyone has arrived.
        readonly property int near: { const end = contentY + 1.6 * height; let n = 0; p.found.forEach((i, at) => { if (plan.at[i.id]?.y < end) n = at + 1 }); return n }
        property int made: 0
        Timer { interval: wall.made ? 16 : 1000; repeat: true; running: wall.made < p.found.length; onTriggered: wall.made = Math.max(wall.made, wall.near) + 3 }
        function reveal(id) { const a = plan.at[id]; if (!a) return; if (a.y < contentY) glide.to = Math.max(0, a.y - 20 * p.k); else if (a.y + a.h > contentY + height - 40 * p.k) glide.to = a.y + a.h - height + 60 * p.k; else return; glide.restart() }
        NumberAnimation on contentY { id: glide; running: false; duration: Motion.base; easing.type: Easing.OutCubic }
        Repeater {
            model: ScriptModel { values: p.found.slice(0, Math.max(wall.near, wall.made)).map(i => i.id) }
            Float {
                id: card
                required property string modelData
                required property int index
                readonly property var q: p.found.find(i => i.id === modelData) ?? ({ kind: "text", preview: "" })
                readonly property var at: wall.plan.at[modelData] ?? ({ x: 0, y: 0, h: 100 })
                readonly property string kd: p.kindOf(q)
                readonly property bool on: p.it?.id === modelData
                order: Math.min(12, 2 + index); depth: 0.25 + (index % 3) * 0.08
                x: at.x; y: at.y; width: wall.cw; height: at.h
                Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Behavior on y { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Pane {
                    visible: card.kd !== "image" && card.kd !== "color"
                    anchors.fill: parent; radius: Theme.r; shade: 0.22
                    tint: card.on ? Theme.mix(Theme.surface, Theme.accentDeep, 0.9) : Theme.surface; density: card.on ? 0.86 : ct.containsMouse ? 0.66 : 0.5; glow: card.on ? 0.2 : 0.05
                }
                Rectangle { visible: card.kd === "color"; anchors.fill: parent; radius: Theme.r; color: card.kd === "color" ? card.q.preview.trim() : "transparent"
                    Txt { x: 20 * p.k; anchors { bottom: parent.bottom; bottomMargin: 18 * p.k } text: card.q.preview; size: Type.lead; weight: 600; color: parent.color.hslLightness > 0.55 ? "#101012" : "#f6f6f8" } }
                Photo { visible: card.kd === "image"; anchors.fill: parent; radius: Theme.r; source: card.kd === "image" ? Paths.url(card.q.file) : ""; decode: 640; dim: card.on || ct.containsMouse ? 0 : 0.18 }
                Txt {
                    visible: card.kd === "text" || card.kd === "code"; x: 20 * p.k; y: 18 * p.k; width: parent.width - 40 * p.k; height: parent.height - 58 * p.k
                    readonly property bool short: card.kd === "text" && text.length < 42
                    text: visible ? card.q.preview.trim().slice(0, 700) : ""; wrapMode: card.kd === "code" ? Text.WrapAnywhere : Text.Wrap; textFormat: Text.PlainText
                    font.family: card.kd === "code" ? Type.mono : Type.text; size: short ? Type.title : card.kd === "code" ? Type.caption : Type.body; weight: short ? 560 : 440; lineHeight: short ? 1.05 : 1.3
                }
                Column { visible: card.kd === "link"; x: 20 * p.k; y: 18 * p.k; width: parent.width - 40 * p.k; spacing: 4 * p.k
                    readonly property var u: card.kd === "link" ? card.q.preview.trim().match(/^(?:\w+:\/\/)?(?:www\.)?([^\/?#]+)(.*)$/) : null
                    Txt { text: parent.u?.[1] ?? ""; size: Type.title; width: parent.width }
                    Txt { text: decodeURIComponent((parent.u?.[2] ?? "").replace(/%(?![0-9a-f]{2})/gi, "%25")); tone: 1; width: parent.width; wrapMode: Text.WrapAnywhere; maximumLineCount: 2 } }
                Txt { visible: card.kd !== "image" && card.kd !== "color"; x: 20 * p.k; anchors { bottom: parent.bottom; bottomMargin: 14 * p.k } width: parent.width - 60 * p.k; text: (card.q.app ? p.from(card.q.app) + ", " : "") + p.when(card.q.time); size: Type.caption; tone: 2 }
                Glyph { visible: !!card.q.pinned; name: "pin"; size: 18 * p.k; color: card.kd === "color" ? "#101012" : Theme.accentSoft; anchors { right: parent.right; bottom: parent.bottom; margins: 14 * p.k } }
                Tap { id: ct; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: e => { if (e.button === Qt.RightButton) Clips.pin(card.modelData, !card.q.pinned); else if (card.on) p.use(card.q); else p.sel = card.modelData } onDoubleClicked: p.use(card.q) }
            }
        }
    }

    // --- the chosen one, whole --------------------------------------------------------------------------------
    Float {
        id: side
        order: 3; depth: 0.55; width: Math.min(460 * p.k, p.width * 0.27); x: p.width - width - p.mx; y: 250 * p.k
        readonly property real want: stage.kd === "image" ? stage.width * (p.it?.h || 1) / (p.it?.w || 1) : stage.kd === "color" ? stage.width : whole.implicitHeight
        height: Math.min(p.height - y - 56 * p.k, Math.max(330 * p.k, want + 190 * p.k)); Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        visible: p.it !== null
        Pane {
            anchors.fill: parent; radius: Theme.rLarge; density: 0.7; glow: 0.12
            Item {
                id: stage; x: 26 * p.k; y: 26 * p.k; width: parent.width - 52 * p.k; height: parent.height - 170 * p.k; clip: true
                readonly property string kd: p.it ? p.kindOf(p.it) : ""
                Photo { visible: stage.kd === "image"; width: parent.width; height: Math.min(parent.height, width * (p.it?.h || 1) / (p.it?.w || 1)); source: visible ? Paths.url(p.it.file) : ""; radius: Theme.rSmall }
                Rectangle { visible: stage.kd === "color"; width: parent.width; height: width; radius: Theme.r; color: visible ? p.it.preview.trim() : "transparent" }
                Flickable { visible: stage.kd !== "image" && stage.kd !== "color"; anchors.fill: parent; contentHeight: whole.implicitHeight; clip: true
                    Txt { id: whole; width: parent.width; text: visible ? p.it?.preview ?? "" : ""; textFormat: Text.PlainText; wrapMode: stage.kd === "text" ? Text.Wrap : Text.WrapAnywhere; elide: Text.ElideNone; font.family: stage.kd === "code" ? Type.mono : Type.text; size: stage.kd === "code" ? Type.body : text.length < 200 ? Type.title : Type.lead; weight: 460; lineHeight: 1.3 } }
            }
            Column { x: 26 * p.k; width: parent.width - 52 * p.k; anchors { bottom: parent.bottom; bottomMargin: 22 * p.k } spacing: 14 * p.k
                Txt { size: Type.caption; tone: 1; width: parent.width
                    text: { const i = p.it; if (!i) return ""; const kd = p.kindOf(i); return p.names[kd] + (i.app ? Lang.t(" de %1", p.from(i.app)) : "") + ", " + p.when(i.time) + (kd === "image" ? ", " + i.w + " × " + i.h : kd === "color" ? "" : i.bytes > 4000 ? ", " + Perf.bytes(i.bytes) : "") } }
                Row { spacing: 8 * p.k
                    Button { text: Lang.t("Copiar"); kind: "solid"; onClicked: p.use(p.it) }
                    Button { visible: stage.kd === "link"; text: Lang.t("Abrir"); onClicked: { Qt.openUrlExternally(p.it.preview.trim()); Shell.close() } }
                    Button { glyph: "pin"; active: !!p.it?.pinned; onClicked: Clips.pin(p.it.id, !p.it.pinned) }
                    Button { glyph: "trash"; kind: "plain"; onClicked: Clips.remove(p.it.id) } } }
        }
    }
    Float {
        visible: p.found.length === 0; order: 2; depth: 0.3; x: p.mx; y: p.height * 0.42; width: 700 * p.k; height: 90 * p.k
        Column { spacing: 8 * p.k
            Txt { size: Type.head; text: !Config.clipboard.enabled ? Lang.t("El historial está apagado") : Clips.items.length ? Lang.t("Nada coincide") : Lang.t("Aún no has copiado nada") }
            Txt { size: Type.lead; tone: 1; text: !Clips.available ? Lang.t("Este compositor no da acceso al portapapeles.") : Clips.items.length ? Lang.t("Prueba con otra palabra o con el nombre de la aplicación.") : Lang.t("Textos, enlaces, colores e imágenes. Nunca contraseñas.") } }
    }
}
