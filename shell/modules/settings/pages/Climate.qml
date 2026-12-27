import QtQuick
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    readonly property var c: Config.weather
    Component.onCompleted: Weather.watchers++
    Component.onDestruction: { Weather.watchers--; Weather.find("") }
    Group {
        note: Lang.t("Los datos son de open-meteo.com, sin cuenta ni clave. Allí viajan lo que escribes al buscar y las coordenadas de la ciudad elegida, y solo mientras miras el clima. Apagado no se consulta nada y se olvida la última previsión.")
        Line { title: Lang.t("Mostrar el clima"); hint: Lang.t("En el panel principal, bajo el astro"); Switch { checked: p.c.on; onToggled: v => Config.weather.on = v } }
    }
    Group {
        title: Lang.t("Dónde")
        Line {
            on: p.c.on
            title: Weather.placed ? p.c.place.name : Lang.t("Ninguna ciudad elegida")
            hint: !Weather.placed ? Lang.t("Escribe la tuya y elígela en la lista") : p.c.place.region + (Weather.now ? "   ·   " + Weather.deg(Weather.now.temp) + ", " + Weather.words(Weather.now.code).toLowerCase() : Weather.trouble ? "   ·   " + Weather.trouble : "")
            Button { visible: Weather.placed; glyph: "trash"; kind: "plain"; onClicked: Config.weather.place = {} }
            Field { id: seek; width: 280 * Theme.k; glyph: "search"; placeholder: Lang.t("Buscar una ciudad"); onEdited: soon.restart()
                onAccepted: { if (!soon.running && Weather.places.length) p.take(Weather.places[0]); else { soon.stop(); Weather.find(text) } } }
        }
        Repeater {
            model: p.c.on ? Weather.places : []
            Item {
                id: hit
                required property var modelData
                x: 12 * Theme.k; width: (parent?.width ?? 0) - 24 * Theme.k; height: 48 * Theme.k
                Rectangle { anchors.fill: parent; radius: Theme.rSmall; color: ht.containsMouse ? Theme.washHover : "transparent" }
                Txt { id: nm; x: 12 * Theme.k; anchors.verticalCenter: parent.verticalCenter; text: hit.modelData.name; weight: 520 }
                Txt { anchors { left: nm.right; leftMargin: 12 * Theme.k; right: parent.right; rightMargin: 12 * Theme.k; verticalCenter: parent.verticalCenter } text: hit.modelData.region; size: Type.caption; tone: 2 }
                Tap { id: ht; anchors.fill: parent; onClicked: p.take(hit.modelData) }
            }
        }
        Txt { visible: text !== ""; x: 24 * Theme.k; height: visible ? 40 * Theme.k : 0; verticalAlignment: Text.AlignVCenter; tone: 2; size: Type.caption
            text: !p.c.on ? "" : Weather.lost ? Weather.lost : Weather.seeking && !Weather.places.length ? Lang.t("Buscando") : Weather.sought && !Weather.places.length ? Lang.t("Ninguna ciudad se llama así") : "" }
    }
    function take(place) { soon.stop(); seek.text = ""; Weather.settle(place) }
    Timer { id: soon; interval: 380; onTriggered: Weather.find(seek.text) }
    Group {
        title: Lang.t("Cómo se cuenta")
        Line { on: p.c.on; title: Lang.t("Temperatura"); Tabs { options: [{ id: "c", text: "°C" }, { id: "f", text: "°F" }]; value: Weather.unit; onPicked: id => Config.weather.unit = id } }
        Line { on: p.c.on; title: Lang.t("Viento"); Tabs { options: [{ id: "kmh", text: "km/h" }, { id: "ms", text: "m/s" }, { id: "mph", text: "mph" }]; value: Weather.wind; onPicked: id => Config.weather.wind = id } }
        Line { on: p.c.on; title: Lang.t("El astro sigue al sol"); hint: p.c.sun && Weather.days.length ? Lang.t("Hoy amanece a las %1 y anochece a las %2", Weather.days[0].rise.slice(11), Weather.days[0].set.slice(11)) : Lang.t("Amanece y anochece con tu ciudad, no siempre a las 6 y a las 18")
            Switch { checked: p.c.sun; onToggled: v => Config.weather.sun = v } }
    }
}
