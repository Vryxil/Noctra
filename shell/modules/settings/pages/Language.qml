import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

// Two greetings. The one you answer to is the language.
Page {
    id: p
    Row {
        id: pair
        width: parent?.width ?? 0; spacing: 16 * Theme.k
        Repeater {
            model: [{ id: "es", hello: "Hola", name: "Español" }, { id: "en", hello: "Hello", name: "English" }]
            Rectangle {
                id: way
                required property var modelData
                readonly property bool on: Lang.code === modelData.id
                width: (pair.width - pair.spacing) / 2; height: 236 * Theme.k; radius: Theme.rLarge
                color: on ? Theme.alpha(Theme.ink, 0.13) : over.containsMouse ? Theme.alpha(Theme.ink, 0.08) : Theme.wash
                Behavior on color { ColorAnimation { duration: Motion.base } }
                Txt {
                    x: 30 * Theme.k; y: 26 * Theme.k; text: way.modelData.hello; size: Type.display1; weight: 620
                    color: way.on ? Theme.ink : Theme.inkMute; Behavior on color { ColorAnimation { duration: Motion.base } }
                }
                Txt { x: 32 * Theme.k; anchors { bottom: parent.bottom; bottomMargin: 26 * Theme.k } text: way.modelData.name; size: Type.lead; tone: way.on ? 0 : 1 }
                Glyph { anchors { right: parent.right; bottom: parent.bottom; margins: 28 * Theme.k } name: "check"; size: 24 * Theme.k; color: Theme.accent; opacity: way.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.base } } }
                Tap { id: over; anchors.fill: parent; onClicked: { Sounds.play("interfaz"); Config.locale.language = way.modelData.id } }
            }
        }
    }
    Group {
        note: Lang.t("Cambia al momento, también en la pantalla de acceso. La orden «noctra» y el instalador hablan el mismo idioma desde la próxima vez.") + "\n" + Lang.t("Los nombres de tus archivos, aplicaciones y redes no se traducen: son como los escribió cada cual.")
        Line {
            title: Lang.t("Seguir al sistema")
            hint: Lang.system === "es" ? Lang.t("Tu sistema está en español") : Lang.t("Tu sistema no está en español, así que toca inglés")
            Switch { checked: Config.locale.language === "auto"; onToggled: v => Config.locale.language = v ? "auto" : Lang.code }
        }
    }
}
