import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services

// The cover is the card.
Item {
    id: n
    readonly property real k: Theme.k
    Component.onCompleted: Media.watchers++
    Component.onDestruction: Media.watchers--
    Pane {
        anchors.fill: parent; radius: Theme.rLarge; glow: 0.12
        Photo { id: art; anchors.fill: parent; radius: Theme.rLarge; source: Media.art; visible: Media.art !== ""; fade: 0.96; zoom: tap.containsMouse ? 1.05 : 1.0
            Behavior on zoom { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } }
        Tap { id: tap; anchors.fill: parent; onClicked: Shell.open("player") }
        Glyph { visible: Media.present && !art.visible; anchors.horizontalCenter: parent.horizontalCenter; y: 84 * n.k; name: "music"; size: 88 * n.k; color: Theme.alpha(Theme.ink, 0.16); weight: 1.2 }
        Column {
            visible: Media.present
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24 * n.k }
            spacing: 4 * n.k
            Txt { text: Media.title; size: Type.title; weight: 600; width: parent.width }
            Txt { text: Media.artist; tone: 1; width: parent.width }
            Item { width: 1; height: 8 * n.k }
            Row {
                spacing: 8 * n.k
                Button { glyph: Media.playing ? "pause" : "play"; kind: "solid"; size: 52 * n.k; onClicked: Media.toggle() }
                Button { glyph: "prev"; kind: "plain"; size: 52 * n.k; enabled: Media.player?.canGoPrevious ?? false; onClicked: Media.prev() }
                Button { glyph: "next"; kind: "plain"; size: 52 * n.k; enabled: Media.player?.canGoNext ?? false; onClicked: Media.next() }
            }
        }
        Column {
            visible: !Media.present
            anchors { left: parent.left; bottom: parent.bottom; margins: 24 * n.k }
            spacing: 6 * n.k
            Glyph { name: "music"; size: 28 * n.k; color: Theme.inkMute }
            Item { width: 1; height: 22 * n.k }
            Txt { text: (Lang.en ? "Silence" : Lang.t("Silencio")); size: Type.title }
            Txt { text: Lang.t("Lo que suene aparecerá aquí"); tone: 2 }
        }
    }
}
