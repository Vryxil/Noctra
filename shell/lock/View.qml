import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// At rest, a poster: the hour, enormous, and the wallpaper. At the first key
// the poster steps back and becomes a door.
FocusScope {
    id: v
    property var door
    property var screen
    readonly property real k: Theme.k
    readonly property real mx: Math.max(56 * k, width * 0.055)
    property real o: door.awake ? 1 : 0                 // 0 poster, 1 door
    Behavior on o { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
    focus: true
    Component.onCompleted: { forceActiveFocus(); Hypr.refresh(); arrive.start() }
    property real r: 0
    NumberAnimation { id: arrive; target: v; property: "r"; to: 1; duration: Motion.drift; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
    Keys.onPressed: e => {
        e.accepted = true
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (door.typed === "") door.awake = true; else door.submit() }
        else if (e.key === Qt.Key_Escape) { door.erase(true); door.awake = false }
        else if (e.key === Qt.Key_Backspace) door.erase(e.modifiers & Qt.ControlModifier)
        else if (e.key === Qt.Key_U && (e.modifiers & Qt.ControlModifier)) door.erase(true)
        else if (e.key === Qt.Key_CapsLock) Qt.callLater(Hypr.refresh)
        // Super + Q is a shortcut that went nowhere, not a letter of the password.
        else if (!(e.modifiers & (Qt.MetaModifier | Qt.ControlModifier)) && e.text !== "" && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127) door.type(e.text)
    }
    MouseArea { anchors.fill: parent; hoverEnabled: false; onClicked: { v.forceActiveFocus(); v.door.awake = true } }

    Photo {
        readonly property string path: Walls.pathFor(v.screen?.name ?? "")
        anchors.fill: parent; radius: 0; zoom: 1.06 - 0.06 * v.r + 0.05 * v.o
        source: width > 0 ? Paths.url(path) : ""                  // before it has a size, its screen is not known either
        decode: Walls.widthFor(path, 1.11)
    }
    ShaderEffect {
        anchors.fill: parent; opacity: v.o * 0.92
        property real presence: 0.40; property real cover: 0.96; property real glow: Theme.dark ? 1 : 0.3
        property vector2d size: Qt.vector2d(width, height); property vector2d light: Qt.vector2d(Theme.light.x, Theme.light.y)
        property color abyss: Theme.abyss; property color glowA: Theme.accent; property color glowB: Theme.second
        property var backdrop: back
        fragmentShader: "../shaders/veil.frag.qsb"
    }
    Image { id: back; source: Theme.backdrop; visible: false }
    Rectangle { anchors.fill: parent; opacity: 1 - v.o; gradient: Gradient { GradientStop { position: 0.35; color: "transparent" } GradientStop { position: 1; color: Theme.alpha(Theme.abyss, 0.72) } } }

    // --- the hour ---------------------------------------------------------------------------------
    Item {
        id: hour
        readonly property real big: Math.min(v.width * 0.27, v.height * 0.46)
        x: v.mx - big * 0.03; y: (v.height - ch.implicitHeight - 118 * v.k) * (1 - v.o) + 40 * v.k * v.o + (1 - v.r) * 40 * v.k
        opacity: v.r
        transformOrigin: Item.TopLeft; scale: 1 - 0.62 * v.o
        Txt { id: ch; text: Clock.time; size: Math.round(hour.big); weight: 580; font.letterSpacing: -size * 0.048; lineHeight: 0.8; elide: Text.ElideNone; renderType: Text.CurveRendering }
    }
    Column {
        x: v.mx; anchors { bottom: parent.bottom; bottomMargin: 52 * v.k } opacity: v.r; spacing: 2 * v.k
        Txt { text: Clock.date.charAt(0).toUpperCase() + Clock.date.slice(1); size: Type.title; weight: 540 }
        Txt { size: Type.lead; tone: 1; text: [Energy.hasBattery ? Math.round(Energy.level * 100) + Lang.t(" %") + (Energy.charging ? Lang.t(", cargando") : "") : "", Net.active || Net.wired ? Net.label : Lang.t("Sin conexión"), Notices.unread ? Notices.unread + (Notices.unread === 1 ? Lang.t(" aviso nuevo") : Lang.t(" avisos nuevos")) : ""].filter(s => s).join("  ·  ") }
    }

    // --- what still matters while away -----------------------------------------------------------------
    Column {
        anchors { right: parent.right; rightMargin: v.mx; bottom: parent.bottom; bottomMargin: 48 * v.k } width: 420 * v.k; spacing: 14 * v.k; opacity: v.r
        Repeater { model: Config.lock.preview ? Notices.pending.slice(0, 3) : []
            Column { required property var modelData; width: parent.width; Txt { text: modelData.app + ": " + modelData.summary; weight: 560; width: parent.width; horizontalAlignment: Text.AlignRight } Txt { visible: text !== ""; text: modelData.body; tone: 1; width: parent.width; horizontalAlignment: Text.AlignRight } } }
        // What is playing is told, not offered: until it opens, this screen only opens.
        Row { visible: Media.present; anchors.right: parent.right; spacing: 14 * v.k
            Column { anchors.verticalCenter: parent.verticalCenter; Txt { anchors.right: parent.right; text: Media.title; weight: 580; width: Math.min(implicitWidth, 250 * v.k) } Txt { anchors.right: parent.right; text: Media.artist; tone: 1; size: Type.caption; width: Math.min(implicitWidth, 250 * v.k) } }
            Photo { width: 56 * v.k; height: width; radius: 14 * v.k; source: Media.art; visible: Media.art !== ""; decode: 128 } }
    }

    // --- the door ----------------------------------------------------------------------------------------
    Column {
        id: gate
        anchors.horizontalCenter: parent.horizontalCenter; y: v.height * 0.42 + (1 - v.o) * 50 * v.k; width: 460 * v.k; spacing: 22 * v.k; opacity: v.o; visible: v.o > 0.01
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Lang.t("Hola, ") + (Quickshell.env("USER") ?? ""); size: Type.head }
        Item {
            id: cap
            width: parent.width; height: 72 * v.k
            transform: Translate { id: shove }
            SequentialAnimation { id: no; NumberAnimation { target: shove; property: "x"; to: -14 * v.k; duration: 60 } NumberAnimation { target: shove; property: "x"; to: 10 * v.k; duration: 80 } NumberAnimation { target: shove; property: "x"; to: 0; duration: 180; easing.type: Easing.OutCubic } }
            Connections { target: v.door; function onRefused() { no.restart() } }
            Pane { anchors.fill: parent; radius: height / 2; density: 0.66; tint: v.door.bad ? Theme.mix(Theme.surface, Theme.crit, 0.3) : Theme.surface; glow: 0.16 }
            Txt { visible: v.door.typed === "" && !v.door.busy; anchors.centerIn: parent; text: Lang.t("Contraseña"); size: Type.lead; tone: 2 }
            // A long password makes its marks close up; they never leave the field.
            Row {
                id: marks
                readonly property real pitch: Math.min(24 * v.k, (cap.width - 152 * v.k) / Math.max(1, count.count))
                readonly property real dot: pitch * 0.54
                anchors.centerIn: parent; spacing: pitch - dot; opacity: v.door.busy ? 0.4 : 1
                Repeater { id: count; model: Math.min(40, v.door.typed.length || (v.door.busy ? 5 : 0))
                    Rectangle { width: marks.dot; height: width; radius: width / 2; color: Theme.ink; scale: 0; Component.onCompleted: scale = 1; Behavior on scale { NumberAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } } }
                SequentialAnimation on opacity { running: v.door.busy && !Motion.still; loops: Animation.Infinite; NumberAnimation { to: 0.9; duration: 380 } NumberAnimation { to: 0.3; duration: 380 } }
            }
            Button { anchors { right: parent.right; rightMargin: 10 * v.k; verticalCenter: parent.verticalCenter } visible: v.door.typed !== "" && !v.door.busy; size: 52 * v.k; glyph: "right"; kind: "solid"; activeFocusOnTab: false; onClicked: v.door.submit() }
        }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; height: 24 * v.k; text: v.door.note || (v.door.caps ? Lang.t("Bloq Mayús está activado") : v.door.busy ? Lang.t("Comprobando") : ""); color: v.door.bad ? Theme.crit : Theme.inkSoft; weight: 540 }
    }

    // Nothing here needs aiming: over all of it, the pointer goes unseen. Clicks pass through.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; cursorShape: Qt.BlankCursor }
}
