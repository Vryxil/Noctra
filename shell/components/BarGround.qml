import QtQuick
import qs.core
import qs.design

// What the top panel rests on. Floating, it is the very sheet of the control
// centre and Ajustes, coloured by the wallpaper. As a strip it is a shade: over
// windows it needs ground; over the wallpaper it is what the slider says, edge
// to edge and a touch deeper at the screen's. Shared with its preview in Ajustes.
Item {
    id: g
    property bool top_: Config.ui.barSide !== "abajo"
    property bool over: Config.ui.bar === "auto"       // it slides over whatever is there
    property real radius: 0                            // of the strip; the sheet is a capsule
    property point windowOrigin: Qt.point(0, 0)
    readonly property real o: Config.ui.barOpacity
    readonly property real near: over ? (o < 0.4 ? o * 2.3 : 0.92 + (o - 0.4) * 0.134) : Math.min(1, o * 1.15)
    readonly property real far: over ? (o < 0.4 ? o * 2 : 0.80 + (o - 0.4) * 0.334) : o
    Loader { anchors.fill: parent; sourceComponent: Theme.barFloats ? sheet : strip }
    // No stage darkens what is behind: a little thinner, it looks like the others.
    Component { id: sheet; Pane { radius: height / 2; density: Config.ui.density - 0.12; depth: Theme.barShadow; shade: 0.3; windowOrigin: g.windowOrigin } }
    Component {
        id: strip
        Rectangle {
            radius: g.radius
            gradient: Gradient {
                GradientStop { position: g.top_ ? 0 : 1; color: Theme.alpha(Theme.abyss, g.near) }
                GradientStop { position: g.top_ ? 1 : 0; color: Theme.alpha(Theme.abyss, g.far) }
            }
        }
    }
}
