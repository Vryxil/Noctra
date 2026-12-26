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
        Line { title: "Bluetooth"; hint: !Blue.available ? "No hay ningún adaptador o BlueZ no está en marcha" : Blue.trouble || Blue.blocked ? Blue.trouble || "Apagado con el interruptor o la tecla del equipo: enciéndelo ahí" : Blue.turning ? "Encendiendo" : Blue.on ? "Visible como " + (Blue.adapter?.name ?? "") + " mientras esta página está abierta" : "Apagado"
            Switch { enabled: Blue.available && !Blue.blocked; checked: Blue.on || Blue.turning; onToggled: v => Blue.set(v) } }
        Line { visible: Blue.on; title: "Permitir que otros me encuentren"; Switch { checked: Blue.adapter?.discoverable ?? false; onToggled: v => Blue.adapter.discoverable = v } }
    }
    Pane {
        visible: Blue.request !== null
        width: parent.width; height: rq.height + 52 * Theme.k; tint: Theme.mix(Theme.surface, Theme.accentDeep, 0.8); density: 0.85
        Column {
            id: rq; x: 28 * Theme.k; y: 26 * Theme.k; width: parent.width - 56 * Theme.k; spacing: 12 * Theme.k
            readonly property var r: Blue.request ?? ({})
            Txt { text: rq.r.kind === "display" ? "Escribe este código en " + rq.r.name : rq.r.kind === "confirm" ? "¿Muestra " + rq.r.name + " este mismo código?" : rq.r.kind === "authorize" ? rq.r.name + " quiere conectarse" : "Código de " + rq.r.name; size: Type.title; width: parent.width }
            Txt { visible: !!rq.r.code; text: String(rq.r.code ?? "").replace(/(\d{3})(\d{3})/, "$1 $2"); size: Type.display1; weight: 560 }
            Field { id: pin; visible: rq.r.kind === "pin" || rq.r.kind === "passkey"; width: 280 * Theme.k; placeholder: "Código"; onAccepted: t => Blue.answer(true, t) }
            Row { spacing: 10 * Theme.k; visible: rq.r.kind !== "display"
                Button { kind: "solid"; text: rq.r.kind === "confirm" ? "Coincide" : rq.r.kind === "authorize" ? "Permitir" : "Enlazar"; onClicked: Blue.answer(true, pin.text) }
                Button { text: "Cancelar"; kind: "plain"; onClicked: Blue.answer(false) } }
        }
    }
    component Dev: Line {
        id: dv
        property var d
        title: d.name || d.address
        hint: d.pairing ? "Enlazando" : d.state === BluetoothDeviceState.Connecting ? "Conectando" : d.connected ? "Conectado" + (d.batteryAvailable ? ", batería " + Math.round(d.battery * 100) + " %" : "") : d.paired ? "Enlazado" : "Disponible"
        Button { visible: dv.d.paired; text: "Olvidar"; kind: "plain"; size: 38 * Theme.k; onClicked: dv.d.forget() }
        Button { size: 38 * Theme.k; enabled: !dv.d.pairing; text: dv.d.connected ? "Desconectar" : dv.d.paired ? "Conectar" : "Enlazar"; onClicked: dv.d.connected ? dv.d.disconnect() : dv.d.paired ? dv.d.connect() : dv.d.pair() }
    }
    Group { visible: Blue.on; title: "Tus dispositivos"; Repeater { model: Blue.devices.filter(d => d.paired); Dev { required property var modelData; d: modelData } } Line { visible: !Blue.devices.some(d => d.paired); title: "Ninguno todavía" } }
    Group { visible: Blue.on; title: "Cerca de aquí"; Repeater { model: Blue.devices.filter(d => !d.paired); Dev { required property var modelData; d: modelData } } Line { visible: !Blue.devices.some(d => !d.paired); title: "Buscando"; hint: "Pon el dispositivo en modo de enlace" } }
}
