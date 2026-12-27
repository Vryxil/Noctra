import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

import Quickshell.Bluetooth
Page {
    id: p
    Component.onCompleted: { Blue.watchers++; Blue.look() }
    Component.onDestruction: Blue.watchers--
    Group {
        Line { title: "Bluetooth"; hint: !Blue.available ? Lang.t("No hay ningún adaptador o BlueZ no está en marcha") : Blue.trouble || Blue.blocked ? Blue.trouble || Lang.t("Apagado con el interruptor o la tecla del equipo: enciéndelo ahí") : Blue.turning ? Lang.t("Encendiendo") : Blue.on ? Lang.t("Visible como ") + (Blue.adapter?.name ?? "") + Lang.t(" mientras esta página está abierta") : Lang.t("Apagado")
            Switch { enabled: Blue.available && !Blue.blocked; checked: Blue.on || Blue.turning; onToggled: v => Blue.set(v) } }
        Line { visible: Blue.on; title: Lang.t("Permitir que otros me encuentren"); Switch { checked: Blue.adapter?.discoverable ?? false; onToggled: v => Blue.adapter.discoverable = v } }
    }
    Pane {
        visible: Blue.request !== null
        width: parent.width; height: rq.height + 52 * Theme.k; tint: Theme.mix(Theme.surface, Theme.accentDeep, 0.8); density: 0.85
        Column {
            id: rq; x: 28 * Theme.k; y: 26 * Theme.k; width: parent.width - 56 * Theme.k; spacing: 12 * Theme.k
            readonly property var r: Blue.request ?? ({})
            Txt { text: rq.r.kind === "display" ? Lang.t("Escribe este código en ") + rq.r.name : rq.r.kind === "confirm" ? Lang.t("¿Muestra ") + rq.r.name + Lang.t(" este mismo código?") : rq.r.kind === "authorize" ? rq.r.name + Lang.t(" quiere conectarse") : Lang.t("Código de ") + rq.r.name; size: Type.title; width: parent.width }
            Txt { visible: !!rq.r.code; text: String(rq.r.code ?? "").replace(/(\d{3})(\d{3})/, "$1 $2"); size: Type.display1; weight: 560 }
            Field { id: pin; visible: rq.r.kind === "pin" || rq.r.kind === "passkey"; width: 280 * Theme.k; placeholder: Lang.t("Código"); onAccepted: t => Blue.answer(true, t) }
            Row { spacing: 10 * Theme.k; visible: rq.r.kind !== "display"
                Button { kind: "solid"; text: rq.r.kind === "confirm" ? Lang.t("Coincide") : rq.r.kind === "authorize" ? Lang.t("Permitir") : Lang.t("Enlazar"); onClicked: Blue.answer(true, pin.text) }
                Button { text: Lang.t("Cancelar"); kind: "plain"; onClicked: Blue.answer(false) } }
        }
    }
    component Dev: Line {
        id: dv
        property var d
        title: d.name || d.address
        hint: d.pairing ? Lang.t("Enlazando") : d.state === BluetoothDeviceState.Connecting ? Lang.t("Conectando") : d.connected ? Lang.t("Conectado") + (d.batteryAvailable ? Lang.t(", batería ") + Math.round(d.battery * 100) + Lang.t(" %") : "") : d.paired ? Lang.t("Enlazado") : Lang.t("Disponible")
        Button { visible: dv.d.paired; text: Lang.t("Olvidar"); kind: "plain"; size: 38 * Theme.k; onClicked: dv.d.forget() }
        Button { size: 38 * Theme.k; enabled: !dv.d.pairing; text: dv.d.connected ? Lang.t("Desconectar") : dv.d.paired ? Lang.t("Conectar") : Lang.t("Enlazar"); onClicked: dv.d.connected ? dv.d.disconnect() : dv.d.paired ? dv.d.connect() : dv.d.pair() }
    }
    Group { visible: Blue.on; title: Lang.t("Tus dispositivos"); Repeater { model: Blue.devices.filter(d => d.paired); Dev { required property var modelData; d: modelData } } Line { visible: !Blue.devices.some(d => d.paired); title: Lang.t("Ninguno todavía") } }
    Group { visible: Blue.on; title: Lang.t("Cerca de aquí"); Repeater { model: Blue.devices.filter(d => !d.paired); Dev { required property var modelData; d: modelData } } Line { visible: !Blue.devices.some(d => !d.paired); title: Lang.t("Buscando"); hint: Lang.t("Pon el dispositivo en modo de enlace") } }
}
