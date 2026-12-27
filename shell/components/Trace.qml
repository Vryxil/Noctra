import QtQuick
import QtQuick.Shapes
import qs.design
import qs.core

// A quantity over time: one line, a breath of light under it, and the exact
// value wherever the pointer is.
Item {
    id: t
    property var values: []
    property var other: []                // optional second series, same axis
    property real max: 1
    readonly property int depth: Math.max(16, values.length)   // the window opens as samples arrive
    property color color: Theme.accent
    property color otherColor: Theme.inkSoft
    property real weight: 2
    property bool probe: false            // crosshair and reading
    property var show: v => Math.round(v * 100) + Lang.t(" %")
    property var age: i => ""
    readonly property int at: probe && hover.hovered ? Math.max(0, Math.min(values.length - 1, Math.round(hover.point.position.x / width * (depth - 1)) - (depth - values.length))) : -1

    function _y(v) { return height - Math.max(0, Math.min(1, v / Math.max(1e-9, max))) * (height - weight * 2) - weight }
    function _path(a, close) {
        if (a.length < 2 || width <= 0) return ""
        const step = width / (depth - 1), x0 = width - (a.length - 1) * step
        let s = "M" + x0.toFixed(1) + " " + _y(a[0]).toFixed(1)
        // Monotone smoothing: control points sit at mid-step, so it never overshoots a real value.
        for (let i = 1; i < a.length; i++) { const x = x0 + i * step, m = (x - step / 2).toFixed(1), y0 = _y(a[i - 1]).toFixed(1), y = _y(a[i]).toFixed(1); s += "C" + m + " " + y0 + " " + m + " " + y + " " + x.toFixed(1) + " " + y }
        return close ? s + "L" + width + " " + height + "L" + x0.toFixed(1) + " " + height + "Z" : s
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient { y1: 0; y2: t.height
                GradientStop { position: 0; color: Theme.alpha(t.color, 0.34) } GradientStop { position: 1; color: Theme.alpha(t.color, 0.0) } }
            PathSvg { path: t._path(t.values, true) }
        }
        ShapePath { strokeColor: t.other.length > 1 ? t.otherColor : "transparent"; strokeWidth: t.weight; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: t._path(t.other, false) } }
        ShapePath { strokeColor: t.color; strokeWidth: t.weight; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: t._path(t.values, false) } }
    }
    HoverHandler { id: hover; enabled: t.probe }
    Item {
        visible: t.at >= 0
        x: (t.at + t.depth - t.values.length) * t.width / (t.depth - 1)
        height: parent.height
        Rectangle { width: 1; height: parent.height; color: Theme.alpha(Theme.ink, 0.22) }
        component Mark: Rectangle { property real v: 0; width: 12 * Theme.k; height: width; radius: width / 2; x: -width / 2; y: t._y(v) - height / 2; border.width: 2; border.color: Theme.base }
        Mark { visible: t.other.length > 0; v: t.other[t.at] ?? 0; color: t.otherColor }
        Mark { v: t.values[t.at] ?? 0; color: t.color }
        Rectangle {
            readonly property real w: tip.implicitWidth + 28 * Theme.k
            x: parent.x + w + 14 > t.width ? -w - 12 : 12; y: 8 * Theme.k; width: w; height: tip.implicitHeight + 18 * Theme.k; radius: Theme.rSmall; color: Theme.overlay
            Column { id: tip; anchors.centerIn: parent
                Txt { text: t.at < 0 ? "" : t.show(t.values[t.at] ?? 0, 0); weight: 600 }
                Txt { visible: t.other.length > 0; text: t.at < 0 ? "" : t.show(t.other[t.at] ?? 0, 1); tone: 1; weight: 560 }
                Txt { text: t.at < 0 ? "" : t.age(t.values.length - 1 - t.at); size: Type.caption; tone: 2 } }
        }
    }
}
