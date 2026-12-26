pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core

// BlueZ. Pairing codes arrive through the agent in noctrad.
Singleton {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool on: adapter?.enabled ?? false
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property var devices: available ? [...adapter.devices.values].filter(d => d.name || d.paired).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name)) : []
    readonly property var linked: devices.filter(d => d.connected)
    readonly property string label: !available ? "Sin adaptador" : blocked ? "Bloqueado" : !on ? "Apagado" : linked.length === 1 ? linked[0].name : linked.length ? linked.length + " dispositivos" : "Encendido"
    property int watchers: 0
    property var request: null            // { kind, name, code, entered }

    function set(v) { if (adapter) adapter.enabled = v }
    function glyphOf(d) {
        const i = d.icon || ""
        return /headset|headphone/.test(i) ? "headphones" : /audio/.test(i) ? "speaker" : /phone/.test(i) ? "phone" : /keyboard/.test(i) ? "keyboard"
             : /mouse|pointing/.test(i) ? "mouse" : /gaming/.test(i) ? "gamepad" : /watch|wearable/.test(i) ? "watch" : /computer/.test(i) ? "laptop" : "bluetooth"
    }
    function answer(accept, value) { Engine.call("bluetooth.answer", { accept: accept, value: value || "" }); request = null }

    Binding { target: root.adapter; property: "discovering"; value: root.watchers > 0; when: root.available && root.on }
    Connections {
        target: Engine
        function onEvent(name, data) {
            if (name !== "bluetooth.pair") return
            if (data.kind === "cancel") { root.request = null; return }
            const d = Bluetooth.devices.values.find(x => x.dbusPath === data.device)
            root.request = { kind: data.kind, code: data.code, entered: data.entered ?? 0, name: d?.name ?? "Dispositivo" }
            if (Shell.active !== "settings") Shell.open("settings", { page: "bluetooth" })
        }
    }
}
