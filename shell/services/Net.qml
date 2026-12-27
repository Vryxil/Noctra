pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import qs.core

// NetworkManager, through Quickshell's native backend.
Singleton {
    id: root
    readonly property bool available: Networking.backend !== NetworkBackendType.None
    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property bool hasWifi: wifiDevice !== null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool blocked: !Networking.wifiHardwareEnabled
    readonly property var networks: hasWifi ? [...wifiDevice.networks.values].sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
    readonly property var active: networks.find(n => n.connected) ?? null
    readonly property bool limited: Networking.connectivity === NetworkConnectivity.Limited || Networking.connectivity === NetworkConnectivity.Portal
    readonly property string label: wired ? Lang.t("Cable") : active ? active.name : !hasWifi ? Lang.t("Sin adaptador") : !wifiOn ? Lang.t("Apagado") : Lang.t("Sin conexión")
    readonly property string detail: wired ? (wired.linkSpeed ? wired.linkSpeed + " Mb/s" : wired.name) : active ? Math.round(active.signalStrength * 100) + Lang.t(" %") : ""
    readonly property string glyph: wired ? "ethernet" : !hasWifi || !wifiOn ? "wifiOff" : active ? bars(active.signalStrength) : "wifi1"
    property int watchers: 0              // scanning only while a list is on screen
    property var failure: null            // { name, reason }
    property string pending: ""

    function bars(s) { return s > 0.62 ? "wifi" : s > 0.32 ? "wifi2" : "wifi1" }
    function secured(n) { return n && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe }
    function needsKey(n) { return secured(n) && !n.known }
    function enterprise(n) { return n && (n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap || n.security === WifiSecurityType.Wpa3SuiteB192) }
    function setWifi(on) { Networking.wifiEnabled = on }
    function join(n, key) {
        failure = null
        pending = n.name
        key ? n.connectWithPsk(key) : n.connect()
    }

    Binding { target: root.wifiDevice; property: "scannerEnabled"; value: root.watchers > 0 && root.wifiOn; when: root.hasWifi }
    Instantiator {
        model: root.networks
        Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) {
                const why = { [ConnectionFailReason.NoSecrets]: Lang.t("contraseña incorrecta o ausente"), [ConnectionFailReason.WifiAuthTimeout]: Lang.t("la autenticación no respondió"), [ConnectionFailReason.WifiNetworkLost]: Lang.t("la red dejó de estar al alcance") }
                root.failure = { name: modelData.name, reason: why[reason] ?? Lang.t("no se pudo conectar") }
                root.pending = ""
            }
            function onConnectedChanged() { if (modelData.connected && root.pending === modelData.name) root.pending = "" }
        }
    }
}
