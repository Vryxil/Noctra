import QtQuick
import qs.core
import qs.design

// A layer at some distance from the viewer. It arrives from depth in its
// turn, and drifts against the pointer in proportion to how close it is.
Item {
    id: f
    property int order: 0
    property real depth: 0.4              // -1 far behind .. 1 close
    property real travel: 26 * Theme.k
    property bool shown: Shell.shown
    property real r: 0
    opacity: Math.min(1, r * 1.25)
    transform: [
        Scale { origin.x: f.width / 2; origin.y: f.height / 2; xScale: 0.955 + 0.045 * f.r; yScale: xScale },
        Translate {
            x: Theme.deep ? Shell.pointer.x * f.depth * -13 * Theme.k : 0
            y: (1 - f.r) * f.travel + (Theme.deep ? Shell.pointer.y * f.depth * -9 * Theme.k : 0)
        }
    ]
    function _go() {
        if (shown) { away.stop(); arrive.restart() } else { arrive.stop(); away.restart() }
    }
    onShownChanged: _go()
    Component.onCompleted: if (shown) _go()
    SequentialAnimation {
        id: arrive
        PauseAnimation { duration: f.order * Motion.step }
        NumberAnimation { target: f; property: "r"; to: 1; duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
    }
    NumberAnimation { id: away; target: f; property: "r"; to: 0; duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.leave }
}
