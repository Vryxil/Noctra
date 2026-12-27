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
    Component.onCompleted: { Net.watchers++; Dns.refresh() }
    Component.onDestruction: Net.watchers--
    Group {
        Line { title: "Wi-Fi"; hint: !Net.available ? Lang.t("NetworkManager no responde") : !Net.hasWifi ? Lang.t("No hay ningún adaptador") : Net.blocked ? Lang.t("Bloqueado por el interruptor del equipo") : Net.active ? Lang.t("Conectado a ") + Net.active.name : Net.wifiOn ? Lang.t("Buscando redes") : Lang.t("Apagado")
            Switch { enabled: Net.hasWifi && !Net.blocked; checked: Net.wifiOn; onToggled: v => Net.setWifi(v) } }
        Line { visible: Net.wired !== null; title: Lang.t("Cable"); hint: Lang.t("Conectado por ") + (Net.wired?.name ?? "") + (Net.wired?.linkSpeed ? ", " + Net.wired.linkSpeed + " Mb/s" : "") ; Glyph { name: "ethernet"; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter } }
        Line { visible: Net.limited; title: Lang.t("Sin salida a internet"); hint: Lang.t("La red responde, pero no llega más allá. Puede pedir un inicio de sesión en el navegador."); Button { text: Lang.t("Comprobar"); onClicked: Networking.checkConnectivity() } }
    }
    Group {
        visible: Net.hasWifi && Net.wifiOn
        title: Lang.t("Redes al alcance")
        Line { visible: Net.networks.length === 0; title: Lang.t("Todavía ninguna") }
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
                    Txt { text: n.modelData.name || Lang.t("Red oculta"); weight: n.modelData.connected ? 580 : 480; width: parent.width }
                    Txt { visible: text !== ""; size: Type.caption; width: parent.width; color: n.failed ? Theme.crit : Theme.inkMute
                        text: n.failed ? Net.failure.reason : n.modelData.stateChanging || Net.pending === n.modelData.name ? Lang.t("Conectando") : n.modelData.connected ? Lang.t("Conectada") : n.modelData.known ? Lang.t("Guardada") : Net.enterprise(n.modelData) ? Lang.t("Red corporativa: configúrala con nmtui o nmcli") : Net.secured(n.modelData) ? Lang.t("Con contraseña") : Lang.t("Abierta") }
                }
                Tap { id: nh; width: parent.width; height: 62 * Theme.k; enabled: !n.modelData.connected && !Net.enterprise(n.modelData); onClicked: { if (Net.needsKey(n.modelData)) { p.asking = n.open ? "" : n.modelData.name; key.input.forceActiveFocus() } else Net.join(n.modelData) } }
                Row {
                    anchors { right: parent.right; rightMargin: 20 * Theme.k } y: (62 * Theme.k - height) / 2; spacing: 8 * Theme.k
                    Button { visible: n.modelData.known && (nh.containsMouse || n.modelData.connected || hot); text: Lang.t("Olvidar"); kind: "plain"; size: 38 * Theme.k; onClicked: n.modelData.forget() }
                    Button { visible: n.modelData.connected; text: Lang.t("Desconectar"); size: 38 * Theme.k; onClicked: n.modelData.disconnect() }
                    Glyph { visible: Net.secured(n.modelData) && !n.modelData.connected; anchors.verticalCenter: parent.verticalCenter; name: "lock"; size: 18 * Theme.k; color: Theme.inkMute }
                }
                Row {
                    visible: n.open; x: 24 * Theme.k; y: 68 * Theme.k; spacing: 10 * Theme.k
                    Field { id: key; property bool peek: false; width: n.width - 260 * Theme.k; placeholder: Lang.t("Contraseña"); secret: !peek; onAccepted: t => { if (t.length >= 8) { Net.join(n.modelData, t); text = ""; p.asking = "" } } }
                    Button { glyph: key.peek ? "eyeOff" : "eye"; onClicked: key.peek = !key.peek }
                    Button { text: Lang.t("Conectar"); kind: "solid"; enabled: key.text.length >= 8; onClicked: key.accepted(key.text) }
                }
            }
        }
    }
    Group {
        id: dns
        visible: Net.available
        title: "DNS"
        note: Dns.failure ? "" : Lang.t("Quien convierte los nombres de las webs en direcciones. Se aplica al momento y sin contraseña, mientras NOCTRA está en marcha; tu perfil de red guardado no cambia.")
        property bool typing: false
        readonly property bool mine: Dns.choice.id === "propio"
        Select {
            title: Lang.t("Servidor"); hint: !Dns.ready ? Lang.t("Conéctate a una red para elegir") : Dns.everywhere ? Lang.t("En todas las redes") : Lang.t("En %1", Dns.name)
            enabled: Dns.ready; rows: 7
            options: [...Dns.presets, { id: "propio", text: Lang.t("Otro"), note: dns.mine ? [...(Dns.choice.v4 ?? []), ...(Dns.choice.v6 ?? [])].join(", ") : Lang.t("Escribe la dirección") }]
            value: dns.typing ? "propio" : Dns.choice.id
            onPicked: id => { dns.typing = id === "propio"; if (!dns.typing) Dns.choose({ id: id }); else own.input.forceActiveFocus() }
        }
        Line {
            visible: dns.typing || dns.mine
            title: Lang.t("Direcciones"); hint: own.bad ? Lang.t("Eso no es una dirección IP") : Lang.t("Una o varias, separadas por comas")
            Field { id: own; property bool bad: false; width: 320 * Theme.k; placeholder: "192.168.1.2, fd00::2"; text: dns.mine ? [...(Dns.choice.v4 ?? []), ...(Dns.choice.v6 ?? [])].join(", ") : ""
                onEdited: bad = false
                onAccepted: t => { const r = Dns.parse(t); bad = r === null; if (r) { dns.typing = false; Dns.choose({ id: "propio", v4: r.v4, v6: r.v6 }) } } }
            Button { text: Lang.t("Usar"); kind: "solid"; enabled: own.text !== ""; onClicked: own.accepted(own.text) }
        }
        Line { title: Lang.t("Usarlo en todas las redes"); hint: Lang.t("También en las que te conectes más adelante. Las wifis con página de acceso pueden necesitar «Automático»."); Switch { checked: Dns.everywhere; onToggled: v => Dns.setEverywhere(v) } }
        Line { visible: Dns.ready; title: Lang.t("Responde ahora"); hint: Dns.failure ? Lang.t("No se pudo cambiar: ") + Dns.failure : Dns.busy ? Lang.t("Cambiando") : ""; Txt { anchors.verticalCenter: parent.verticalCenter; text: Dns.using.slice(0, 2).join(", ") || Lang.t("Ninguno"); tone: 1 } }
    }
}
