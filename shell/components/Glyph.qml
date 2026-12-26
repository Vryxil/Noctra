import QtQuick
import QtQuick.Shapes
import qs.design

Item {
    id: g
    property string name
    property real size: Math.round(22 * Theme.k)
    property color color: Theme.ink
    property real weight: 1.7
    readonly property var paths: Glyphs.get(name)
    implicitWidth: size; implicitHeight: size
    Shape {
        width: 24; height: 24
        scale: g.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: g.color; strokeWidth: g.weight; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.paths.stroke }
        }
        ShapePath {
            strokeColor: "transparent"; strokeWidth: -1; fillColor: g.color
            PathSvg { path: g.paths.fill }
        }
    }
}
