pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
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

    // With a balance the sides differ: the louder one is the volume.
    readonly property real volume: sink?.audio ? Math.max(0, ...sink.audio.volumes) : 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    // At zero nothing is heard either, so the icon is the same as when muted.
    readonly property string glyph: muted || volume < 0.005 ? "mute" : volume < 0.34 ? "speakerLow" : "speaker"
    readonly property string micGlyph: micMuted || micVolume < 0.005 ? "micOff" : "mic"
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
    function setVolume(v) { if (hasSink) { sink.audio.muted = false; _spread(Math.max(0, Math.min(ceiling, v)), balance) } }

    // --- balance ---------------------------------------------------------------
    // -1 left .. 1 right, read back from the channels themselves. Speakers in
    // the middle (centre, subwoofer) are left alone.
    readonly property var sides: (sink?.audio?.channels ?? []).map(c => { const n = PwAudioChannel.toString(c); return /left/i.test(n) ? -1 : /right/i.test(n) ? 1 : 0 })
    readonly property bool canBalance: sides.includes(-1) && sides.includes(1)
    property real _kept: 0                // at zero volume the channels cannot tell
    readonly property real balance: {
        if (!canBalance) return 0
        const v = sink.audio.volumes, side = s => Math.max(0, ...v.filter((x, i) => sides[i] === s)), l = side(-1), r = side(1), m = Math.max(l, r)
        return m < 0.001 ? _kept : Math.round((r - l) / m * 100) / 100
    }
    onSinkChanged: { _kept = 0; _ask(true) }
    function setBalance(b) { if (canBalance) { _kept = Math.abs(b) < 0.05 ? 0 : Math.max(-1, Math.min(1, b)); _spread(volume, _kept) } }
    function _spread(v, b) {
        if (!canBalance || !b) { sink.audio.volumes = sink.audio.volumes.map(() => v); return }
        _kept = b
        sink.audio.volumes = sides.map(s => s < 0 ? v * Math.min(1, 1 - b) : s > 0 ? v * Math.min(1, 1 + b) : v)
    }

    // --- what kind of thing is sounding ------------------------------------------
    // The same card feeds speakers and headphones: only the active port knows which.
    property string _port: ""
    property real _asked: 0
    function _ask(now) { if (hasSink && !port.running && (now || Date.now() - _asked > 1500)) { _asked = Date.now(); port.running = true } }
    Process {
        id: port
        command: ["pactl", "--format=json", "list", "sinks"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const s = JSON.parse(text).find(x => x.name === root.sink?.name), p = s?.ports?.find(x => x.name === s.active_port)
                    root._port = [p?.type, p?.name, s?.properties?.["device.form_factor"], s?.properties?.["device.icon_name"], s?.properties?.["device.bus"]].filter(x => x).join(" ").toLowerCase()
                } catch (e) { root._port = "" }
            }
        }
    }
    readonly property string kind: {
        const s = _port + " " + (sink?.name ?? "").toLowerCase() + " " + (sink?.description ?? "").toLowerCase()
        if (/headphone|headset|hands-?free|earpiece|earbud|auricular|buds|airpods|wh-|wf-/.test(s)) return Lang.t("Auriculares")
        if (/hdmi|displayport|\biec958|\bspdif|monitor|\btv\b/.test(_port || s)) return /iec958|spdif/.test(s) ? Lang.t("Salida digital") : "Monitor"
        if (/speaker|altavo|line-?out|lineout/.test(s)) return Lang.t("Altavoces")
        if (/bluetooth|bluez/.test(s)) return "Bluetooth"
        return Lang.t("Volumen")
    }
    function setMic(v) { if (hasSource) { source.audio.muted = false; source.audio.volume = Math.max(0, Math.min(1, v)) } }
    function bump(d) { setVolume(Math.round((volume + d * Config.audio.step / 100) * 100) / 100); root.volumeTouched() }
    function toggleMute() { if (hasSink) { sink.audio.muted = !sink.audio.muted; root.volumeTouched() } }
    function toggleMic() { if (hasSource) { source.audio.muted = !source.audio.muted; root.micTouched() } }
    function useSink(n) { Pipewire.preferredDefaultAudioSink = n }
    function useSource(n) { Pipewire.preferredDefaultAudioSource = n }

    // Ignore the burst of changes while PipeWire is still populating.
    Timer { running: root.ready; interval: 1200; onTriggered: root._armed = true }
    onVolumeChanged: { _ask(false); if (_armed) volumeTouched() }
    onMutedChanged: if (_armed) volumeTouched()
    onMicMutedChanged: if (_armed) micTouched()
}
