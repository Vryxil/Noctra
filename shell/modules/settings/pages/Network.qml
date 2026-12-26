import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

import Quickshell.Networking
Page {
    id: p
    property string asking: ""
    Component.onCompleted: Net.watchers++
    Component.onDestruction: Net.watchers--
    Group {
        Line { title: "Wi-Fi"; hint: !Net.available ? "NetworkManager no responde" : !Net.hasWifi ? "No hay ningún adaptador" : Net.blocked ? "Bloqueado por el interruptor del equipo" : Net.active ? "Conectado a " + Net.active.name : Net.wifiOn ? "Buscando redes" : "Apagado"
            Switch { enabled: Net.hasWifi && !Net.blocked; checked: Net.wifiOn; onToggled: v => Net.setWifi(v) } }
        Line { visible: Net.wired !== null; title: "Cable"; hint: "Conectado por " + (Net.wired?.name ?? "") + (Net.wired?.linkSpeed ? ", " + Net.wired.linkSpeed + " Mb/s" : "") ; Glyph { name: "ethernet"; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter } }
        Line { visible: Net.limited; title: "Sin salida a internet"; hint: "La red responde, pero no llega más allá. Puede pedir un inicio de sesión en el navegador."; Button { text: "Comprobar"; onClicked: Networking.checkConnectivity() } }
    }
    Group {
        visible: Net.hasWifi && Net.wifiOn
        title: "Redes al alcance"
        Line { visible: Net.networks.length === 0; title: "Todavía ninguna" }
        Repeater {
            model: Net.networks
            Item {
                id: n
                required property var modelData
                readonly property bool open: p.asking === modelData.name
                readonly property bool failed: Net.failure?.name === modelData.name
                width: parent.width; height: (open ? 128 : 62) * Theme.k; clip: true
                Behavior on height { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                Rectangle { anchors { fill: parent; leftMargin: 8 * Theme.k; rightMargin: 8 * Theme.k } radius: Theme.rSmall; color: n.modelData.connected ? Theme.washHover : nh.containsMouse || n.open ? Theme.wash : "transparent" }
                Glyph { id: sg; x: 24 * Theme.k; y: 20 * Theme.k; name: Net.bars(n.modelData.signalStrength); color: n.modelData.connected ? Theme.accent : Theme.inkSoft }
                Column {
                    anchors { left: sg.right; leftMargin: 16 * Theme.k } y: (62 * Theme.k - height) / 2; width: parent.width - 330 * Theme.k
                    Txt { text: n.modelData.name || "Red oculta"; weight: n.modelData.connected ? 580 : 480; width: parent.width }
                    Txt { visible: text !== ""; size: Type.caption; width: parent.width; color: n.failed ? Theme.crit : Theme.inkMute
                        text: n.failed ? Net.failure.reason : n.modelData.stateChanging || Net.pending === n.modelData.name ? "Conectando" : n.modelData.connected ? "Conectada" : n.modelData.known ? "Guardada" : Net.enterprise(n.modelData) ? "Red corporativa: configúrala con nmtui o nmcli" : Net.secured(n.modelData) ? "Con contraseña" : "Abierta" }
                }
                Tap { id: nh; width: parent.width; height: 62 * Theme.k; enabled: !n.modelData.connected && !Net.enterprise(n.modelData); onClicked: { if (Net.needsKey(n.modelData)) { p.asking = n.open ? "" : n.modelData.name; key.input.forceActiveFocus() } else Net.join(n.modelData) } }
                Row {
                    anchors { right: parent.right; rightMargin: 20 * Theme.k } y: (62 * Theme.k - height) / 2; spacing: 8 * Theme.k
                    Button { visible: n.modelData.known && (nh.containsMouse || n.modelData.connected || hot); text: "Olvidar"; kind: "plain"; size: 38 * Theme.k; onClicked: n.modelData.forget() }
                    Button { visible: n.modelData.connected; text: "Desconectar"; size: 38 * Theme.k; onClicked: n.modelData.disconnect() }
                    Glyph { visible: Net.secured(n.modelData) && !n.modelData.connected; anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 18 * Theme.k; color: Theme.inkMute }
                }
                Row {
                    visible: n.open; x: 24 * Theme.k; y: 68 * Theme.k; spacing: 10 * Theme.k
                    Field { id: key; property bool peek: false; width: n.width - 260 * Theme.k; placeholder: "Contraseña"; secret: !peek; onAccepted: t => { if (t.length >= 8) { Net.join(n.modelData, t); text = ""; p.asking = "" } } }
                    Button { glyph: key.peek ? "eyeOff" : "eye"; onClicked: key.peek = !key.peek }
                    Button { text: "Conectar"; kind: "solid"; enabled: key.text.length >= 8; onClicked: key.accepted(key.text) }
                }
            }
        }
    }
}
