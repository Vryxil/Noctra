import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    property var themes: []
    property bool all: false
    Component.onCompleted: Engine.call("icons.themes", {}, t => p.themes = t)
    readonly property var fams: Qt.fontFamilies().filter(f => !/^(Mona Sans|Monaspace|Noto Sans|Noto Serif) .+/.test(f) || /Mono|Display$|Neon|Argon|Xenon|Radon|Krypton/.test(f))
    readonly property var monos: fams.filter(f => /mono|code|hack|courier|consol|terminal|typewriter|iosevka|fira code|cascadia|monaspace/i.test(f))
    Group {
        title: Lang.t("Letra")
        Select { title: Lang.t("Interfaz"); value: Config.ui.fontText; options: p.fams.filter(f => !p.monos.includes(f) && !/emoji|symbol|math|icons/i.test(f)).map(f => ({ id: f, text: f, font: f, note: f === "Mona Sans" ? Lang.t("la de NOCTRA") : "" })); onPicked: v => Config.ui.fontText = v }
        Select { title: Lang.t("Terminal y código"); hint: Lang.t("También en Kitty"); value: Config.ui.fontMono; options: p.monos.map(f => ({ id: f, text: f, font: f })); onPicked: v => Config.ui.fontMono = v }
        Range { title: Lang.t("Tamaño de la interfaz"); hint: Lang.t("Se suma al ajuste automático por resolución"); value: Config.ui.scale; from: 0.8; to: 1.4; step: 0.083; onReleased: v => Config.ui.scale = Math.round(v * 20) / 20; onMoved: v => {} }
    }
    Group {
        title: Lang.t("Iconos de archivos"); note: Lang.t("NOCTRA dibuja las carpetas con tu paleta y toma el resto del tema que elijas aquí. Papirus y cualquier otro tema instalado aparecen solos.")
        Repeater {
            model: p.themes
            Item {
                id: th
                required property var modelData
                readonly property bool on: Config.theme.icons === modelData.id
                width: parent.width; height: 74 * Theme.k
                Rectangle { anchors { fill: parent; leftMargin: 8 * Theme.k; rightMargin: 8 * Theme.k } radius: Theme.rSmall; color: th.on ? Theme.washHover : tt.containsMouse ? Theme.wash : "transparent" }
                Column { x: 24 * Theme.k; anchors.verticalCenter: parent.verticalCenter; Txt { text: th.modelData.name; weight: th.on ? 580 : 480 } Txt { text: th.modelData.id; size: Type.caption; tone: 2 } }
                Row { anchors { right: parent.right; rightMargin: 60 * Theme.k; verticalCenter: parent.verticalCenter } spacing: 14 * Theme.k
                    Repeater { model: th.modelData.samples; Image { required property string modelData; width: 40 * Theme.k; height: width; sourceSize: Qt.size(80, 80); source: Paths.url(modelData); asynchronous: true } } }
                Glyph { visible: th.on; name: "check"; color: Theme.accent; size: 20 * Theme.k; anchors { right: parent.right; rightMargin: 26 * Theme.k; verticalCenter: parent.verticalCenter } }
                Tap { id: tt; anchors.fill: parent; onClicked: Config.theme.icons = th.modelData.id }
            }
        }
        Line { visible: p.themes.length === 0; title: Lang.t("No hay temas de iconos instalados"); hint: Lang.t("papirus-icon-theme está en los repositorios oficiales") }
    }
    aside: [
        Column {
            width: parent.width; spacing: 4 * Theme.k
            Txt { text: "Aa"; size: Math.round(170 * Theme.k); weight: 560; font.letterSpacing: -10 * Theme.k; lineHeight: 0.9 }
            Txt { text: Lang.t("Luz, sombra y lo que hay entre medias."); size: Type.title; width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.1 }
            Item { width: 1; height: 16 * Theme.k }
            Txt { text: Lang.t("fn luz(h: f32) -> f32 {\n    (h * PI / 12.0).cos()\n}"); font.family: Type.mono; tone: 1; lineHeight: 1.4 }
        }
    ]
}
