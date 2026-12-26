pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.core

// PipeWire: devices, volumes and per-application streams.
Singleton {
    id: root
    readonly property bool ready: Pipewire.ready
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property list<PwNode> sinks: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink)
    readonly property list<PwNode> sources: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && !n.isSink)
    readonly property list<PwNode> streams: Pipewire.nodes.values.filter(n => n.audio && n.isStream && (n.type & PwNodeType.AudioOutStream) === PwNodeType.AudioOutStream)
    readonly property real ceiling: Config.audio.boost ? 1.5 : 1.0

    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property bool hasSink: !!sink?.audio
    readonly property bool hasSource: !!source?.audio
    property bool _armed: false
    signal volumeTouched()       // changes from anywhere, for the OSD
    signal micTouched()

    PwObjectTracker { objects: [...root.sinks, ...root.sources, ...root.streams] }

    // Peak metering captures audio, so it only runs while something shows it.
    property int meters: 0
    readonly property real peak: meter.enabled ? meter.peak : 0
    readonly property list<real> peaks: meter.enabled ? meter.peaks : []
    readonly property real micPeak: micMeter.enabled ? micMeter.peak : 0
    PwNodePeakMonitor { id: meter; node: root.sink; enabled: root.meters > 0 && root.hasSink }
    PwNodePeakMonitor { id: micMeter; node: root.source; enabled: root.meters > 0 && root.hasSource && !root.micMuted }

    function nameOf(n) { return n ? (n.nickname || n.description || n.name) : "" }
    function glyphOf(n) {
        const s = ((n?.name ?? "") + " " + (n?.properties?.["device.icon-name"] ?? "") + " " + (n?.description ?? "")).toLowerCase()
        if (/headphone|headset|auricular|buds/.test(s)) return "headphones"
        if (/hdmi|displayport|monitor/.test(s)) return "monitor"
        if (n && !n.isSink) return "mic"
        return "speaker"
    }
    function setVolume(v) { if (hasSink) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(ceiling, v)) } }
    function setMic(v) { if (hasSource) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1, v)) } }
    function bump(d) { setVolume(Math.round((volume + d * Config.audio.step / 100) * 100) / 100); root.volumeTouched() }
    function toggleMute() { if (hasSink) { sink.audio.muted = !sink.audio.muted; root.volumeTouched() } }
    function toggleMic() { if (hasSource) { source.audio.muted = !source.audio.muted; root.micTouched() } }
    function useSink(n) { Pipewire.preferredDefaultAudioSink = n }
    function useSource(n) { Pipewire.preferredDefaultAudioSource = n }

    // Ignore the burst of changes while PipeWire is still populating.
    Timer { running: root.ready; interval: 1200; onTriggered: root._armed = true }
    onVolumeChanged: if (_armed) volumeTouched()
    onMutedChanged: if (_armed) volumeTouched()
    onMicMutedChanged: if (_armed) micTouched()
}
