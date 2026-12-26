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
        Level { width: parent.width; height: 76 * Theme.k; label: Audio.hasSink ? "Volumen" : "Sin salida de audio"; enabled: Audio.hasSink; glyph: Audio.muted ? "mute" : "speaker"; off: Audio.muted; value: Audio.volume; max: Audio.ceiling; reading: Audio.muted ? "silencio" : Math.round(Audio.volume * 100) + ""
            onMoved: v => Audio.setVolume(v); onGlyphClicked: Audio.toggleMute() }
        Level { width: parent.width; height: 76 * Theme.k; label: Audio.hasSource ? "Micrófono" : "Sin micrófono"; enabled: Audio.hasSource; glyph: Audio.micMuted ? "micOff" : "mic"; off: Audio.micMuted; value: Audio.micVolume; reading: Audio.micMuted ? "silencio" : Math.round(Audio.micVolume * 100) + ""
            onMoved: v => Audio.setMic(v); onGlyphClicked: Audio.toggleMic() }
        Item {
            visible: Audio.hasSource && !Audio.micMuted; width: parent.width; height: 26 * Theme.k
            Txt { id: hear; x: 6 * Theme.k; anchors.verticalCenter: parent.verticalCenter; text: Audio.micPeak > 0.02 ? "Te oye" : "Habla para probar"; size: Type.caption; tone: 2; width: 130 * Theme.k }
            Rectangle { anchors { left: hear.right; right: parent.right; rightMargin: 6 * Theme.k; verticalCenter: parent.verticalCenter } height: 4 * Theme.k; radius: 2; color: Theme.wash
                Rectangle { height: parent.height; radius: 2; color: Theme.accent; width: parent.width * Math.min(1, Audio.micPeak * 1.4); Behavior on width { SmoothedAnimation { velocity: -1; duration: 90 } } } }
        }
    }
    Group { title: "Salida"; Repeater { model: Audio.sinks; Device { required property var modelData; node: modelData; on: modelData === Audio.sink; onUse: Audio.useSink(modelData) } }
        Line { visible: Audio.sinks.length === 0; title: "PipeWire no ofrece ninguna salida" } }
    Group { title: "Entrada"; Repeater { model: Audio.sources; Device { required property var modelData; node: modelData; on: modelData === Audio.source; onUse: Audio.useSource(modelData) } }
        Line { visible: Audio.sources.length === 0; title: "No hay micrófonos conectados" } }
    Group {
        title: "Aplicaciones"
        Line { visible: Audio.streams.length === 0; title: "Nada suena ahora mismo"; hint: "Cada aplicación tendrá su propio volumen aquí" }
        Repeater { model: Audio.streams; Range { required property var modelData; title: modelData.properties?.["application.name"] ?? Audio.nameOf(modelData); hint: modelData.properties?.["media.name"] ?? ""; value: modelData.audio?.volume ?? 0; onMoved: v => modelData.audio.volume = v } }
    }
    Group {
        title: "Comportamiento"
        Line { title: "Permitir más del 100 %"; hint: "Amplifica por software hasta 150 %; puede distorsionar"; Switch { checked: Config.audio.boost; onToggled: v => { Config.audio.boost = v; if (!v && Audio.volume > 1) Audio.setVolume(1) } } }
        Range { title: "Paso de las teclas"; value: Config.audio.step; from: 1; to: 10; step: 0.11; show: v => Math.round(v) + " %"; onMoved: v => Config.audio.step = Math.round(v) }
    }
}
