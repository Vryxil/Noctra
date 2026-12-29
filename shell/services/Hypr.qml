pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Everything NOCTRA changes in Hyprland. Edits go out twice: live through
// `hyprctl eval`, and into ~/.config/hypr/noctra/settings.lua for next time.
Singleton {
    id: root
    property var monitors: []
    property var devices: ({ mice: [], keyboards: [] })
    property string version: ""
    property string failure: ""
    readonly property bool on: Shell.onHyprland

    function refresh() { if (on) { mon.running = true; dev.running = true } }
    Component.onCompleted: { refresh(); if (on) ver.running = true }
    Process { id: mon; command: ["hyprctl", "-j", "monitors", "all"]; stdout: StdioCollector { onStreamFinished: { try { root.monitors = JSON.parse(text) } catch (e) {} } } }
    Process { id: dev; command: ["hyprctl", "-j", "devices"]; stdout: StdioCollector { onStreamFinished: { try { root.devices = JSON.parse(text) } catch (e) {} } } }
    Process { id: ver; command: ["hyprctl", "-j", "version"]; stdout: StdioCollector { onStreamFinished: { try { const v = JSON.parse(text); root.version = v.version || v.tag } catch (e) {} } } }
    Connections { target: Quickshell; function onScreensChanged() { again.restart() } }
    Timer { id: again; interval: 500; onTriggered: root.refresh() }

    // --- Lua serialisation ---------------------------------------------------
    function lua(v) {
        if (v === null || v === undefined) return "nil"
        if (typeof v === "string") return '"' + v.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"'
        if (typeof v !== "object") return String(v)
        if (Array.isArray(v)) return "{ " + v.map(lua).join(", ") + " }"
        return "{ " + Object.keys(v).filter(k => v[k] !== undefined && v[k] !== null).map(k => (/^[a-z_]\w*$/i.test(k) ? k : "[" + lua(k) + "]") + " = " + lua(v[k])).join(", ") + " }"
    }
    Process {
        id: evalProc
        property var done
        stdout: StdioCollector { id: evalOut }
        onExited: code => { const t = evalOut.text.trim(), good = code === 0 && /^ok/i.test(t); root.failure = good ? "" : t; const d = done; done = null; d?.(good, t); root._pump() }
    }
    property var _queue: []
    function run(code, done) { _queue.push({ code: code, done: done }); _pump() }
    function _pump() {
        if (evalProc.running || !_queue.length) return
        const j = _queue.shift()
        if (!on) { j.done?.(false, Lang.t("Hyprland no está en marcha")); return }
        evalProc.done = j.done
        evalProc.command = ["hyprctl", "eval", j.code]
        evalProc.running = true
    }

    // --- persistence -----------------------------------------------------------
    function monitorSpec(name, c) {
        return { output: name, mode: c.disabled ? undefined : c.mode, position: c.disabled ? undefined : c.position, scale: c.disabled ? undefined : c.scale, transform: c.transform || undefined,
                 vrr: c.vrr, bitdepth: c.bitdepth, cm: c.cm, mirror: c.mirror || undefined, disabled: c.disabled || undefined }
    }
    function touchSpec(hypr, c) {
        const s = { name: hypr }
        for (const k of ["enabled", "natural_scroll", "tap_to_click", "disable_while_typing", "scroll_method", "scroll_factor", "sensitivity", "accel_profile", "clickfinger_behavior", "tap_and_drag", "drag_lock", "middle_button_emulation", "drag_3fg"])
            if (c[k] !== undefined) s[k] = c[k]
        return s
    }
    function save() { flush.restart() }
    Timer {
        id: flush; interval: 300
        onTriggered: {
            const l = ["-- Escrito por los Ajustes de NOCTRA. Los cambios manuales se pierden:", "-- usa noctra/user.lua para tus propios ajustes."]
            const m = Config.displays.monitors, t = Config.input.touchpad
            for (const n in m) l.push("hl.monitor(" + root.lua(root.monitorSpec(n, m[n])) + ")")
            for (const n in t) if (n !== "gestures") l.push("hl.device(" + root.lua(root.touchSpec(n, t[n])) + ")")
            const g = t.gestures ?? {}
            if (g.workspaces) l.push('hl.gesture({ fingers = ' + (g.fingers ?? 3) + ', direction = "horizontal", action = "workspace" })')
            if (g.dashboard) l.push('hl.gesture({ fingers = ' + (g.fingers ?? 3) + ', direction = "up", action = function() hl.dispatch(hl.dsp.global("noctra:dashboard")) end })')
            l.push('return ' + root.tail)
            file.setText(l.join("\n") + "\n")
        }
    }
    FileView { id: file; path: Paths.hypr + "/settings.lua"; printErrors: false; atomicWrites: true; onLoaded: root.fit() }
    // The side where the panel holds its place: windows sit closer to it there.
    readonly property string edge: Config.ui.bar !== "fija" ? "" : Config.ui.barSide === "abajo" ? "bottom" : "top"
    // Read back by init.lua, before the shell is up.
    readonly property string tail: '{ panel = "' + edge + '"' + (Config.pointer.on ? ', pointer = "' + Pointer.name + '", pointer_size = ' + Config.pointer.size : "") + " }"
    onEdgeChanged: Qt.callLater(fit)
    Connections { target: Config; function onLoaded() { Qt.callLater(root.fit) } }
    function fit() {
        if (!on || !Config.ready || flush.running) return
        const now = file.text()
        if ((/panel = "(\w*)"/.exec(now)?.[1] ?? "top") !== edge) { save(); reloadSoon.restart() }
        else if (!now.includes("return " + tail)) save()
    }

    // --- monitors ----------------------------------------------------------------
    // A bad mode can leave the user blind, so changes revert unless confirmed.
    property var trial: null              // { before, next, until, seconds }
    function tryMonitors(next) {
        const before = JSON.parse(JSON.stringify(Config.displays.monitors))
        for (const m of monitors) if (!before[m.name]) before[m.name] = describe(m)
        _apply(next, ok => {
            if (!ok) { root.trial = null; root._apply(before) }
            again.restart()
        })
        // counted from the click: the way back must not depend on an answer
        trial = { before: before, next: next, until: Date.now() + 15000, seconds: 15 }
    }
    function keepMonitors() { if (!trial) return; Config.displays.monitors = Object.assign({}, Config.displays.monitors, trial.next); trial = null; save(); refresh() }
    function revertMonitors() { if (!trial) return; const b = trial.before; trial = null; _apply(b); again.restart() }
    // Hyprland compares the new rule with the one in force to see if there is anything
    // to do, and leaves vrr out of it: changed on its own, it is never applied. So a
    // field it does compare moves along by a hair and goes back once a frame has passed.
    property int _turn: 0
    function _apply(set, done) {
        const turn = ++_turn       // only the latest request gets to finish
        settle.stop()
        run(_rules(set, 0.001), (ok, out) => { if (ok && turn === _turn) { settle.set = set; settle.restart() } done?.(ok, out) })
    }
    function _rules(set, hair) {
        return Object.keys(set).map(n => {
            const sat = Math.round((monitors.find(m => m.name === n)?.sdrSaturation ?? 1) * 100) / 100
            return "hl.monitor(" + lua(Object.assign(monitorSpec(n, set[n]), { sdrsaturation: sat + hair })) + ")"
        }).join("; ")
    }
    Timer { id: settle; property var set: ({}); interval: 300; onTriggered: root.run(root._rules(set, 0), () => again.restart()) }
    function describe(m) {
        return { mode: m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2), position: m.x + "x" + m.y, scale: m.scale, transform: m.transform, vrr: m.vrr ? 1 : 0,
                 bitdepth: /2101010|1010102|16161616/.test(m.currentFormat ?? "") ? 10 : 8, disabled: m.disabled }
    }
    Timer { running: root.trial !== null; interval: 1000; repeat: true; onTriggered: { const t = root.trial, left = Math.ceil((t.until - Date.now()) / 1000); if (left <= 0) root.revertMonitors(); else root.trial = Object.assign({}, t, { seconds: left }) } }

    // --- touchpad ------------------------------------------------------------------
    function touch(hypr, key, value) {
        const t = Object.assign({}, Config.input.touchpad)
        t[hypr] = Object.assign({}, t[hypr])
        t[hypr][key] = value
        Config.input.touchpad = t
        run("hl.device(" + lua(touchSpec(hypr, t[hypr])) + ")")
        save()
    }
    function gesture(key, value) {
        const t = Object.assign({}, Config.input.touchpad)
        t.gestures = Object.assign({}, t.gestures)
        t.gestures[key] = value
        Config.input.touchpad = t
        save()
        reloadSoon.restart()              // gestures can only be redefined by a config reload
    }
    Timer { id: reloadSoon; interval: 700; onTriggered: if (root.on) Quickshell.execDetached(["hyprctl", "reload", "config-only"]) }
}
