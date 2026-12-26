import QtQuick
import QtQuick.Shapes
import qs.design

// The same folder the icon theme gives Dolphin, drawn live in the accent.
Item {
    id: f
    property real size: 64 * Theme.k
    property color tone: Theme.accent
    implicitWidth: size; implicitHeight: size
    Shape {
        width: 64; height: 64; scale: f.size / 64; transformOrigin: Item.TopLeft; preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient { y1: 11; x2: 0; y2: 53; GradientStop { position: 0; color: Theme.mix(Theme.abyss, f.tone, 0.62) } GradientStop { position: 1; color: Theme.mix(Theme.abyss, f.tone, 0.42) } }
            PathSvg { path: "M6 19c0-4.4 3.6-8 8-8h10.6c2.3 0 4.5 1 6 2.7l2.6 3c.8.8 1.9 1.3 3 1.3H50c4.4 0 8 3.6 8 8v18c0 4.4-3.6 8-8 8H14c-4.4 0-8-3.6-8-8Z" }
        }
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient { x1: 6; y1: 24; x2: 50; y2: 54; GradientStop { position: 0; color: Theme.accentSoft } GradientStop { position: 0.55; color: f.tone } GradientStop { position: 1; color: Theme.mix(Theme.abyss, f.tone, 0.74) } }
            PathSvg { path: "M4.6 32.5C4.2 27.8 7.9 24 12.5 24h39c4.6 0 8.3 3.8 7.9 8.5l-1.2 13.3c-.4 4.7-4.3 8.2-9 8.2H14.8c-4.7 0-8.6-3.5-9-8.2Z" }
        }
    }
}
