import QtQuick
import qs.design
import qs.components
import qs.services

// A connection: tap to switch, the arrow leads to its settings. Lit when on.
Pane {
    id: c
    property string title
    property string state_
    property string detail
    property string glyph
    property bool on: false
    property bool can: true
    signal flip()
    signal more()
    radius: Theme.r
    tint: on && can ? Theme.mix(Theme.surface, Theme.accentDeep, 0.85) : Theme.surface
    density: on ? 0.74 : 0.62
    glow: on ? 0.16 : 0.06
    Behavior on glow { NumberAnimation { duration: Motion.base } }
    scale: tap.pressed && can ? 0.975 : 1
    Behavior on scale { NumberAnimation { duration: Motion.quick; easing.type: Easing.OutCubic } }
    Tap { id: tap; anchors.fill: parent; enabled: c.can; onClicked: { Sounds.play("interfaz"); c.flip() } }
    Glyph { x: 20 * Theme.k; y: 20 * Theme.k; name: c.glyph; size: Math.round(28 * Theme.k); color: c.on ? Theme.accentSoft : Theme.inkMute }
    Button { anchors { right: parent.right; top: parent.top; margins: 10 * Theme.k } glyph: "right"; kind: "plain"; size: 40 * Theme.k; onClicked: c.more() }
    Column {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 * Theme.k }
        spacing: 2 * Theme.k
        Txt { text: c.title; size: Type.caption; tone: 1 }
        Txt { text: c.state_; size: Type.lead; weight: 560; width: parent.width; tone: c.on ? 0 : 2 }
        Txt { visible: text !== ""; text: c.detail; size: Type.caption; tone: 2; width: parent.width }
    }
}
