pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Bridge to noctrad: one process, one pipe, JSON lines both ways.
Singleton {
    id: root
    property bool online: false
    property var machine: ({})
    property var touchpads: []
    property string error: ""
    signal event(string name, var data)

    property int _next: 1
    property var _waiting: ({})
    property int _crashes: 0

    // ok(data) / fail(reason) are optional.
    function call(cmd, args, ok, fail) {
        const id = _next++
        if (ok || fail) _waiting[id] = { ok: ok, fail: fail }
        if (!proc.running) { fail?.(Lang.t("el motor no está en marcha")); delete _waiting[id]; return }
        proc.write(JSON.stringify({ id: id, cmd: cmd, args: args || {} }) + "\n")
    }

    function _line(text) {
        let m
        try { m = JSON.parse(text) } catch (e) { return }
        if (m.ev) {
            if (m.ev === "ready") { machine = m.data.machine; touchpads = m.data.touchpads; online = true; _crashes = 0; error = "" }
            event(m.ev, m.data)
            return
        }
        const w = _waiting[m.id]
        if (!w) { if (!m.ok) console.warn("noctrad:", m.error); return }
        delete _waiting[m.id]
        if (m.ok) w.ok?.(m.data)
        else w.fail ? w.fail(Lang.said(m.error)) : console.warn("noctrad:", m.error)
    }

    Process {
        id: proc
        command: [Paths.engine]
        running: true
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root._line(line) }
        stderr: SplitParser { onRead: line => console.warn("noctrad:", line) }
        onExited: code => {
            root.online = false
            root._waiting = {}
            root._crashes++
            root.error = Lang.t("noctrad terminó (código ") + code + ")"
            if (root._crashes < 6) respawn.start()
        }
    }
    // Backs off so a broken build cannot spin.
    Timer { id: respawn; interval: Math.min(8000, 250 * Math.pow(2, root._crashes)); onTriggered: proc.running = true }
}
