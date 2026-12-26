pragma Singleton
import QtQuick
import Quickshell
import qs.core

// Telemetry subscription. Sampling starts with the first holder and stops
// with the last one.
Singleton {
    id: root
    property int light: 0                 // holders wanting only the summary
    property int full: 0                  // holders wanting processes and disks
    property var now: ({ cpu: { load: 0, cores: [], freq: [] }, mem: { total: 1, used: 0, swapTotal: 0, swapUsed: 0 }, gpu: [], io: { read: 0, write: 0 }, net: { rx: 0, tx: 0, links: [] }, procs: [], disks: [] })
    property bool warm: false
    readonly property int depth: 120
    property var cpu: []
    property var mem: []
    property var gpu: []
    property var rx: []
    property var tx: []
    property var rd: []
    property var wr: []
    signal sampled()

    readonly property bool wanted: light + full > 0
    function _sync() {
        if (!Engine.online) return
        if (wanted) Engine.call("perf.start", { interval: full > 0 ? Config.perf.interval : Math.max(2000, Config.perf.interval), detail: full > 0 })
        else { Engine.call("perf.stop", {}); warm = false }
    }
    onLightChanged: Qt.callLater(_sync)
    onFullChanged: Qt.callLater(_sync)
    Connections { target: Config.perf; function onIntervalChanged() { root._sync() } }
    function _push(a, v) { const b = a.length >= depth ? a.slice(a.length - depth + 1) : a.slice(); b.push(v); return b }
    Connections {
        target: Engine
        function onOnlineChanged() { root._sync() }
        function onEvent(name, d) {
            if (name !== "perf") return
            if (!d.procs) { d.procs = root.now.procs; d.disks = root.now.disks }
            root.now = d
            root.cpu = root._push(root.cpu, d.cpu.load)
            root.mem = root._push(root.mem, d.mem.used / d.mem.total)
            root.gpu = root._push(root.gpu, d.gpu.find(g => g.busy !== undefined)?.busy ?? 0)
            root.rx = root._push(root.rx, d.net.rx); root.tx = root._push(root.tx, d.net.tx)
            root.rd = root._push(root.rd, d.io.read); root.wr = root._push(root.wr, d.io.write)
            root.warm = true
            root.sampled()
        }
    }
    function bytes(v, rate) {
        const u = ["B", "kB", "MB", "GB", "TB"]
        let i = 0
        while (v >= 1000 && i < 4) { v /= 1000; i++ }
        return (v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)) + " " + u[i] + (rate ? "/s" : "")
    }
    function gib(v) { return (v / 1073741824).toFixed(v < 107374182400 ? 1 : 0) }
    function uptime(s) { const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60); return (d ? d + " d " : "") + (h || d ? h + " h " : "") + m + " min" }
}
