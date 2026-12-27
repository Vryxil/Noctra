import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    Component.onCompleted: Audio.meters++
    Component.onDestruction: Audio.meters--
    component Device: Item {
        id: dv
        property var node
        property bool on: false
        signal use()
        width: parent?.width ?? 0; height: 60 * Theme.k
        Rectangle { anchors { fill: parent; leftMargin: 8 * Theme.k; rightMargin: 8 * Theme.k } radius: Theme.rSmall; color: dv.on ? Theme.washHover : dt.containsMouse ? Theme.wash : "transparent" }
        Glyph { id: dg; x: 24 * Theme.k; anchors.verticalCenter: parent.verticalCenter; name: Audio.glyphOf(dv.node); color: dv.on ? Theme.accent : Theme.inkMute }
        Txt { anchors { left: dg.right; leftMargin: 16 * Theme.k; right: parent.right; rightMargin: 60 * Theme.k; verticalCenter: parent.verticalCenter } text: Audio.nameOf(dv.node); weight: dv.on ? 560 : 460; tone: dv.on ? 0 : 1 }
        Glyph { visible: dv.on; name: "check"; size: 20 * Theme.k; color: Theme.accent; anchors { right: parent.right; rightMargin: 26 * Theme.k; verticalCenter: parent.verticalCenter } }
        Tap { id: dt; anchors.fill: parent; onClicked: dv.use() }
    }
    Column {
        width: parent.width; spacing: 14 * Theme.k
        Level { width: parent.width; height: 76 * Theme.k; label: Audio.hasSink ? Lang.t("Volumen") : Lang.t("Sin salida de audio"); enabled: Audio.hasSink; glyph: Audio.glyph; off: Audio.muted; value: Audio.volume; max: Audio.ceiling; reading: Audio.muted ? "silencio" : Math.round(Audio.volume * 100) + ""
            onMoved: v => Audio.setVolume(v); onGlyphClicked: Audio.toggleMute() }
        // Drawn from the centre: how far, and to which side.
        Item {
            id: bal
            visible: Audio.canBalance; width: parent.width; height: 56 * Theme.k
            readonly property real b: ba.pressed ? ba.held : Audio.balance
            readonly property real knob: 22 * Theme.k
            Txt { id: bt; x: 6 * Theme.k; anchors.verticalCenter: parent.verticalCenter; text: "Balance"; weight: 500; width: 130 * Theme.k }
            Txt { id: bv; anchors { right: parent.right; rightMargin: 6 * Theme.k; verticalCenter: parent.verticalCenter } width: 130 * Theme.k; horizontalAlignment: Text.AlignRight; tone: 1
                text: Math.abs(bal.b) < 0.005 ? Lang.t("Centrado") : (bal.b < 0 ? Lang.t("Izquierda ") : Lang.t("Derecha ")) + Math.round(Math.abs(bal.b) * 100) + Lang.t(" %") }
            Txt { id: bl; anchors { left: bt.right; verticalCenter: parent.verticalCenter } text: Lang.en ? "L" : "I"; size: Type.caption; tone: 2 }
            Txt { id: br; anchors { right: bv.left; verticalCenter: parent.verticalCenter } text: Lang.en ? "R" : "D"; size: Type.caption; tone: 2 }
            Item {
                id: rail; anchors { left: bl.right; right: br.left; leftMargin: 14 * Theme.k; rightMargin: 14 * Theme.k; verticalCenter: parent.verticalCenter } height: parent.height
                readonly property real mid: width / 2
                readonly property real at: mid + bal.b * (width - bal.knob) / 2
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6 * Theme.k; radius: height / 2; color: Theme.wash }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 6 * Theme.k; radius: height / 2; color: Theme.accent; x: Math.min(parent.mid, parent.at); width: Math.abs(parent.at - parent.mid) }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.mid - 1; width: 2; height: 14 * Theme.k; radius: 1; color: Theme.inkMute; visible: Math.abs(bal.b) > 0.04 }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.at - width / 2; width: bal.knob; height: width; radius: width / 2; color: Theme.ink; scale: ba.pressed ? 0.86 : 1; Behavior on scale { NumberAnimation { duration: Motion.quick } } }
                MouseArea { id: ba; property real held: 0; anchors.fill: parent; hoverEnabled: true; preventStealing: true; cursorShape: Qt.PointingHandCursor
                    function put(x) { const v = Math.max(-1, Math.min(1, (x - rail.mid) / ((width - bal.knob) / 2))); held = Math.abs(v) < 0.05 ? 0 : Math.round(v * 100) / 100; Audio.setBalance(held) }
                    onPressed: e => put(e.x); onPositionChanged: e => { if (pressed) put(e.x) } onDoubleClicked: Audio.setBalance(0)
                    onWheel: e => Audio.setBalance(Audio.balance + (e.angleDelta.y > 0 ? 0.05 : -0.05)) }
            }
        }
        Level { width: parent.width; height: 76 * Theme.k; label: Audio.hasSource ? Lang.t("Micrófono") : Lang.t("Sin micrófono"); enabled: Audio.hasSource; glyph: Audio.micGlyph; off: Audio.micMuted; value: Audio.micVolume; reading: Audio.micMuted ? "silencio" : Math.round(Audio.micVolume * 100) + ""
            onMoved: v => Audio.setMic(v); onGlyphClicked: Audio.toggleMic() }
        Item {
            visible: Audio.hasSource && !Audio.micMuted; width: parent.width; height: 26 * Theme.k
            Txt { id: hear; x: 6 * Theme.k; anchors.verticalCenter: parent.verticalCenter; text: Audio.micPeak > 0.02 ? Lang.t("Te oye") : Lang.t("Habla para probar"); size: Type.caption; tone: 2; width: 130 * Theme.k }
            Rectangle { anchors { left: hear.right; right: parent.right; rightMargin: 6 * Theme.k; verticalCenter: parent.verticalCenter } height: 4 * Theme.k; radius: 2; color: Theme.wash
                Rectangle { height: parent.height; radius: 2; color: Theme.accent; width: parent.width * Math.min(1, Audio.micPeak * 1.4); Behavior on width { SmoothedAnimation { velocity: -1; duration: 90 } } } }
        }
    }
    Group { title: Lang.t("Salida"); Repeater { model: Audio.sinks; Device { required property var modelData; node: modelData; on: modelData === Audio.sink; onUse: Audio.useSink(modelData) } }
        Line { visible: Audio.sinks.length === 0; title: Lang.t("PipeWire no ofrece ninguna salida") } }
    Group { title: Lang.t("Entrada"); Repeater { model: Audio.sources; Device { required property var modelData; node: modelData; on: modelData === Audio.source; onUse: Audio.useSource(modelData) } }
        Line { visible: Audio.sources.length === 0; title: Lang.t("No hay micrófonos conectados") } }
    Group {
        title: Lang.t("Aplicaciones")
        Line { visible: Audio.streams.length === 0; title: Lang.t("Nada suena ahora mismo"); hint: Lang.t("Cada aplicación tendrá su propio volumen aquí") }
        Repeater { model: Audio.streams; Range { required property var modelData; title: modelData.properties?.["application.name"] ?? Audio.nameOf(modelData); hint: modelData.properties?.["media.name"] ?? ""; value: modelData.audio?.volume ?? 0; onMoved: v => modelData.audio.volume = v } }
    }
    Group {
        title: Lang.t("Comportamiento")
        Line { title: Lang.t("Permitir más del 100 %"); hint: Lang.t("Amplifica por software hasta 150 %; puede distorsionar"); Switch { checked: Config.audio.boost; onToggled: v => { Config.audio.boost = v; if (!v && Audio.volume > 1) Audio.setVolume(1) } } }
        Range { title: Lang.t("Paso de las teclas"); value: Config.audio.step; from: 1; to: 10; step: 0.11; show: v => Math.round(v) + Lang.t(" %"); onMoved: v => Config.audio.step = Math.round(v) }
    }
}
