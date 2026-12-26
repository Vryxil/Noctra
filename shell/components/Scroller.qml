import QtQuick
import qs.design

// Vertical scrolling with a hairline that only shows while it is useful.
Flickable {
    id: s
    default property alias items: col.data
    property alias spacing: col.spacing
    property real inset: 0
    contentWidth: width; contentHeight: col.implicitHeight + inset * 2
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickDeceleration: 2600
    maximumFlickVelocity: 5200
    Column { id: col; y: s.inset; width: s.width }
    MouseArea { anchors.fill: parent; z: -1; acceptedButtons: Qt.NoButton; parent: s }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse
        onWheel: e => { glide.stop(); glide.to = Math.max(0, Math.min(s.contentHeight - s.height, (glide.running ? glide.to : s.contentY) - e.angleDelta.y * 1.1)); glide.start() }
    }
    NumberAnimation { id: glide; target: s; property: "contentY"; duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
    Rectangle {
        parent: s
        anchors.right: parent.right
        visible: s.contentHeight > s.height + 1
        width: 3 * Theme.k; radius: width / 2; color: Theme.alpha(Theme.ink, 0.28)
        y: s.visibleArea.yPosition * s.height; height: Math.max(24, s.visibleArea.heightRatio * s.height)
        opacity: s.moving || glide.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.slow } }
    }
}
