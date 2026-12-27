import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    // Ajustes covers the real one, so this is how it will look over your wallpaper.
    Item {
        id: look
        width: parent?.width ?? 0; height: 190 * Theme.k
        readonly property bool up: Config.ui.barSide !== "abajo"
        readonly property bool floats: Theme.barFloats
        readonly property real air: floats ? 12 * Theme.k : 0
        Photo { anchors.fill: parent; radius: Theme.r; source: Paths.url(Walls.current); centre: Qt.point(0.5, look.up ? 0 : 1) }
        Item {
            x: look.air; y: look.up ? look.air : parent.height - height - look.air; width: parent.width - 2 * look.air; height: (look.floats ? 40 : 48) * Theme.k; clip: !look.floats
            opacity: Config.ui.bar === "oculta" ? 0 : 1; Behavior on opacity { NumberAnimation { duration: Motion.base } }
            BarGround { readonly property real spare: look.floats ? 0 : radius; width: parent.width; height: parent.height + spare; y: look.up ? 0 : -spare; radius: Theme.r; top_: look.up }
            Rectangle { x: (look.floats ? 7 : 16) * Theme.k; anchors.verticalCenter: parent.verticalCenter; width: 40 * Theme.k; height: 26 * Theme.k; radius: height / 2; color: Theme.ink; Txt { anchors.centerIn: parent; text: "1"; color: Theme.abyss; weight: 640 } }
            Txt { anchors.centerIn: parent; text: Qt.formatTime(new Date(), "HH:mm"); weight: 620 }
            Row { anchors { right: parent.right; rightMargin: (look.floats ? 16 : 20) * Theme.k; verticalCenter: parent.verticalCenter } spacing: 12 * Theme.k
                Repeater { model: ["wifi", "speaker"]; Glyph { required property string modelData; name: modelData; size: 18 * Theme.k; color: Theme.ink } } }
        }
        Txt { anchors.centerIn: parent; visible: Config.ui.bar === "oculta"; text: Lang.t("Sin panel"); tone: 1 }
    }
    Group {
        Line { title: Lang.t("Presencia"); hint: ({ fija: Lang.t("Siempre a la vista, reserva su espacio"), auto: Lang.t("Aparece al llevar el puntero al borde"), oculta: Lang.t("Solo atajos de teclado") })[Config.ui.bar]; Tabs { options: [{ id: "fija", text: Lang.t("Fija") }, { id: "auto", text: Lang.t("Al acercarme") }, { id: "oculta", text: Lang.t("Oculta") }]; value: Config.ui.bar; onPicked: v => Config.ui.bar = v } }
        Line { title: Lang.t("Estilo"); on: Config.ui.bar !== "oculta"; hint: Theme.barFloats ? Lang.t("Cristal separado del borde, como el resto de NOCTRA") : Lang.t("De lado a lado, pegada al borde"); Tabs { options: [{ id: "flotante", text: Lang.t("Flotante") }, { id: "franja", text: Lang.t("Franja") }]; value: Theme.barFloats ? "flotante" : "franja"; onPicked: v => Config.ui.barStyle = v } }
        Line { title: Lang.t("Lugar"); on: Config.ui.bar !== "oculta"; Tabs { options: [{ id: "arriba", text: Lang.t("Arriba") }, { id: "abajo", text: Lang.t("Abajo") }]; value: Config.ui.barSide; onPicked: v => Config.ui.barSide = v } }
        Range { visible: Theme.barFloats; title: Lang.t("Transparencia"); on: Theme.glass && Config.ui.bar !== "oculta"; hint: Lang.t("Cuánto deja ver el cristal, aquí y en el resto de NOCTRA"); value: 1 - Config.ui.density; from: 0; to: 0.7
            onMoved: v => Config.ui.density = Math.round((1 - v) * 100) / 100 }
        Range { visible: !Theme.barFloats; title: Lang.t("Opacidad"); on: Config.ui.bar !== "oculta"; hint: value < 0.02 ? Lang.t("Solo el texto sobre el fondo") : value > 0.98 ? Lang.t("Un panel sólido") : Lang.t("Cuánto se oscurece el fondo bajo el panel"); value: Config.ui.barOpacity
            onMoved: v => Config.ui.barOpacity = Math.round(v * 100) / 100 }
    }
}
