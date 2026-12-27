import QtQuick
import qs.core
import qs.design

// The shade under the top panel. Over windows it needs ground; over the
// wallpaper it is what the slider says, edge to edge and a touch deeper at the
// screen's. Shared with its preview in Ajustes.
Rectangle {
    id: g
    property bool top_: Config.ui.barSide !== "abajo"
    property bool over: Config.ui.bar === "auto"       // it slides over whatever is there
    readonly property real o: Config.ui.barOpacity
    readonly property real near: over ? (o < 0.4 ? o * 2.3 : 0.92 + (o - 0.4) * 0.134) : Math.min(1, o * 1.15)
    readonly property real far: over ? (o < 0.4 ? o * 2 : 0.80 + (o - 0.4) * 0.334) : o
    gradient: Gradient {
        GradientStop { position: g.top_ ? 0 : 1; color: Theme.alpha(Theme.abyss, g.near) }
        GradientStop { position: g.top_ ? 1 : 0; color: Theme.alpha(Theme.abyss, g.far) }
    }
}
