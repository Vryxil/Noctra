import QtQuick
import qs.core
import qs.design
import qs.services

// One notice. The same object floats over the desktop and rests in the stack.
Item {
    id: c
    property var e: ({ actions: [], summary: "", body: "", urgency: 1, progress: -1, time: 0 })
    property bool toast: false
    property bool piled: false             // on top of a folded group: a touch spreads it, its buttons still work
    property bool compact: false           // resting under others: only its edge matters
    readonly property bool hot: hv.hovered || reply.input.activeFocus
    readonly property bool critical: e.urgency === 2
    readonly property string pic: e.image && !String(e.image).startsWith("image://icon") && e.image !== e.icon ? e.image : ""
    // A message brings the face of who wrote it, not a picture to look at. It rests
    // small, and what can be done with it comes out when the pointer is on it.
    readonly property bool chat: e.category === "mensaje"
    readonly property bool face: chat && pic !== ""
    readonly property bool open: !compact && (!chat || hot)
    property bool named: true
    signal gone()
    signal spread()
    implicitHeight: Math.max(body.implicitHeight + 40 * Theme.k, 84 * Theme.k)
    function when(t) { const s = (Clock.now.getTime() - t) / 1000; return s < 60 ? Lang.t("ahora") : s < 3600 ? Math.floor(s / 60) + " min" : Qt.formatTime(new Date(t), "HH:mm") }

    HoverHandler { id: hv }
    transform: Translate { x: drag.offset }
    opacity: 1 - Math.min(0.8, Math.abs(drag.offset) / Math.max(1, c.width))
    QtObject { id: drag; property real offset: 0; Behavior on offset { enabled: !tap.pressed; NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } }

    Pane {
        anchors.fill: parent; radius: Theme.r
        tint: c.critical ? Theme.mix(Theme.surface, Theme.crit, 0.13) : c.toast ? Theme.raised : Theme.surface
        density: c.toast ? 0.86 : c.e.urgency === 0 ? 0.46 : 0.66
        glow: c.critical ? 0.24 : 0.08; glowColor: c.critical ? Theme.crit : Theme.accent
        shade: c.toast ? 0.5 : 0.3
        windowOrigin: c.toast ? toastOrigin : Qt.point(0, 0)
    }
    property point toastOrigin: Qt.point(0, 0)
    MouseArea {
        id: tap
        property real x0: 0
        property bool dragging: false
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.MiddleButton; preventStealing: dragging
        cursorShape: c.piled || c.e.hasDefault ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: m => { x0 = mapToItem(c.parent, m.x, 0).x; dragging = false }
        onPositionChanged: m => { const d = mapToItem(c.parent, m.x, 0).x - x0; if (dragging || Math.abs(d) > 10) { dragging = true; drag.offset = d } }
        onReleased: m => {
            if (m.button === Qt.MiddleButton) return c.leave(1)
            if (dragging) { if (Math.abs(drag.offset) > c.width * 0.28) c.leave(Math.sign(drag.offset)); else drag.offset = 0 }
            else if (c.piled) c.spread()
            else if (c.e.hasDefault) Notices.invoke(c.e.id, "default")
        }
    }
    function leave(dir) { drag.offset = dir * width * 1.1; bye.restart() }
    Timer { id: bye; interval: Motion.quick; onTriggered: { c.gone(); Notices.dismiss(c.e.id) } }

    Row {
        id: body
        x: 20 * Theme.k; y: 20 * Theme.k; width: parent.width - 40 * Theme.k; spacing: 16 * Theme.k
        opacity: c.compact ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
        Item {
            width: 44 * Theme.k; height: width
            Photo { visible: c.face; anchors.fill: parent; source: c.face ? c.pic : ""; radius: width / 2; decode: Math.ceil(width * 2) }
            AppIcon { id: ic; anchors { right: parent.right; bottom: parent.bottom; margins: c.face ? -4 * Theme.k : 0 } name: c.e.icon ?? ""; size: c.face ? 20 * Theme.k : parent.width; width: size; height: size; visible: path !== "" }
            Rectangle { anchors.fill: parent; radius: width / 2; visible: !ic.visible && !c.face; color: c.critical ? Theme.alpha(Theme.crit, 0.2) : Theme.wash
                Glyph { anchors.centerIn: parent; name: c.critical ? "alert" : c.e.glyph || "bell"; size: 22 * Theme.k; color: c.critical ? Theme.crit : Theme.accentSoft } }
        }
        Column {
            width: parent.width - 60 * Theme.k; spacing: 5 * Theme.k
            Item {
                width: parent.width; height: head.height
                Row { id: head; spacing: 8 * Theme.k
                    Txt { visible: c.named; text: c.e.app ?? ""; size: Type.caption; tone: 1; width: Math.min(implicitWidth, 260 * Theme.k) }
                    Txt { text: c.when(c.e.time); size: Type.caption; tone: 2 }
                    Txt { visible: c.critical; text: Lang.t("Urgente"); size: Type.caption; weight: 600; color: Theme.crit } }
                Button { anchors { right: parent.right; rightMargin: -6 * Theme.k; verticalCenter: parent.verticalCenter } visible: c.hot; glyph: "close"; kind: "plain"; size: 32 * Theme.k; onClicked: c.leave(1) }
            }
            Txt { text: c.e.summary ?? ""; size: Type.lead; weight: 580; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: c.chat && !c.hot ? 1 : 2 }
            Txt { visible: text !== ""; text: String(c.e.body ?? "").replace(/\n/g, "<br>"); textFormat: Text.StyledText; tone: 1; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: c.hot && !c.toast ? 14 : c.chat && !c.hot ? 2 : 3; lineHeight: 1.12; linkColor: Theme.accentSoft; onLinkActivated: l => Qt.openUrlExternally(l) }
            Photo { visible: c.pic !== "" && !c.face; width: parent.width; height: visible ? 170 * Theme.k : 0; source: c.face ? "" : c.pic; radius: Theme.rSmall }
            Rectangle { visible: c.e.progress >= 0; width: parent.width; height: 6 * Theme.k; radius: height / 2; color: Theme.wash; Rectangle { height: parent.height; radius: height / 2; color: Theme.accent; width: Math.max(height, parent.width * Math.min(100, c.e.progress) / 100); Behavior on width { NumberAnimation { duration: Motion.base } } } }
            Flow {
                visible: c.e.actions?.length > 0 && c.open; width: parent.width; spacing: 8 * Theme.k; topPadding: 6 * Theme.k
                Repeater { model: c.e.actions ?? []; Button { required property var modelData; text: modelData.text; size: 38 * Theme.k; onClicked: Notices.invoke(c.e.id, modelData.id) } }
            }
            Field { id: reply; visible: !!c.e.reply && c.open; width: parent.width; placeholder: c.e.replyHint ?? Lang.t("Responder"); onAccepted: t => { if (t.trim()) Notices.reply(c.e.id, t) } }
        }
    }
}
