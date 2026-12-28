pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.core

// BlueZ. Pairing codes arrive through the agent in noctrad.
Singleton {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool present: adapter !== null
    // BlueZ says "blocked" for two different things: a lock the system put, which we can
    // lift, and a physical switch, which only a hand can. Some laptops go further and
    // unplug the adapter while the first one is on.
    property bool softLock: false
    property bool hardLock: false
    property bool turning: false
    property string trouble: ""
    readonly property bool available: present || softLock || hardLock
    readonly property bool on: adapter?.enabled ?? false
    readonly property bool held: adapter?.state === BluetoothAdapterState.Blocked
    readonly property bool blocked: hardLock && !on
    readonly property var devices: present ? [...adapter.devices.values].filter(d => d.name || d.paired).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name)) : []
    readonly property var linked: devices.filter(d => d.connected)
    readonly property string label: !available ? Lang.t("Sin adaptador") : blocked ? Lang.t("Bloqueado") : turning ? Lang.t("Encendiendo") : !on ? Lang.t("Apagado") : linked.length === 1 ? linked[0].name : linked.length ? linked.length + Lang.t(" dispositivos") : Lang.t("Encendido")
    property int watchers: 0
    property var request: null            // { kind, name, code, entered }

    function set(v) {
        trouble = ""; waking = false; Config.bluetooth.off = !v
        if (!v) { turning = false; if (adapter) adapter.enabled = false; return }
        if (present && !held) { adapter.enabled = true; return }
        turning = true; late.restart(); lift.running = true
    }
    // The lock goes first, then BlueZ notices, and only then can it be switched on.
    function _finish() { if (turning && present && !held) { turning = false; late.stop(); if (!adapter.enabled) adapter.enabled = true } }
    function look() { if (!locks.running) locks.running = true }
    onHeldChanged: { look(); Qt.callLater(_finish) }
    onPresentChanged: { look(); wake(); Qt.callLater(_finish) }
    onOnChanged: if (on) { turning = false; trouble = ""; late.stop() }
    Component.onCompleted: { look(); wake() }
    // BlueZ switches every adapter on as it finds it, at boot and when one comes back,
    // and may do it a moment after showing it. If it was left off, off it goes again.
    property bool waking: false
    function wake() { if (present) { waking = true; awake.restart() } }
    Timer { id: awake; interval: 15000; onTriggered: root.waking = false }
    Timer { running: root.waking && root.on && Config.ready && Config.bluetooth.off; interval: 500; repeat: true; triggeredOnStart: true; onTriggered: root.adapter.enabled = false }
    // A switch moved by hand is not always announced: look again when it could matter.
    Connections { target: Shell; function onActiveChanged() { if (Shell.active !== "" && (root.held || root.softLock || root.hardLock)) root.look() } }
    Timer { id: late; interval: 6000; onTriggered: { root.turning = false; root.trouble = root.present ? Lang.t("El adaptador no ha querido encenderse") : Lang.t("El adaptador no ha vuelto a aparecer"); root.look() } }
    Process { id: lift; command: ["rfkill", "unblock", "bluetooth"]; onExited: code => { if (code !== 0) { root.turning = false; late.stop(); root.trouble = Lang.t("El sistema no deja quitar el bloqueo") } root.look(); root._finish() } }
    Process {
        id: locks
        command: ["rfkill", "-n", "-r", "-o", "TYPE,SOFT,HARD"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").map(x => x.trim().split(/\s+/)).filter(x => x[0] === "bluetooth")
            root.softLock = l.some(x => x[1] === "blocked"); root.hardLock = l.some(x => x[2] === "blocked")
        } }
    }
    function glyphOf(d) {
        const i = d.icon || ""
        return /headset|headphone/.test(i) ? "headphones" : /audio/.test(i) ? "speaker" : /phone/.test(i) ? "phone" : /keyboard/.test(i) ? "keyboard"
             : /mouse|pointing/.test(i) ? "mouse" : /gaming/.test(i) ? "gamepad" : /watch|wearable/.test(i) ? "watch" : /computer/.test(i) ? "laptop" : "bluetooth"
    }
    function answer(accept, value) { Engine.call("bluetooth.answer", { accept: accept, value: value || "" }); request = null }

    // Just switched on, the adapter turns the first request down: ask until it takes it.
    readonly property bool seeking: present && on && watchers > 0
    onSeekingChanged: if (!seeking && adapter?.discovering) adapter.discovering = false
    Timer { running: root.seeking && !root.adapter.discovering; interval: 900; repeat: true; triggeredOnStart: true; onTriggered: root.adapter.discovering = true }
    Connections {
        target: Engine
        function onEvent(name, data) {
            if (name !== "bluetooth.pair") return
            if (data.kind === "cancel") { root.request = null; return }
            const d = Bluetooth.devices.values.find(x => x.dbusPath === data.device)
            root.request = { kind: data.kind, code: data.code, entered: data.entered ?? 0, name: d?.name ?? Lang.t("Dispositivo") }
            if (Shell.active !== "settings") Shell.open("settings", { page: "bluetooth" })
        }
    }
}
