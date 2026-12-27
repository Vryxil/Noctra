import QtQuick
import qs.design
import qs.components
import qs.core

// A slider row with its reading.
Line {
    id: r
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.02
    property var show: v => Math.round(v * 100) + Lang.t(" %")
    property real wide: 260 * Theme.k
    signal moved(real v)
    signal released(real v)
    Slider { anchors.verticalCenter: parent.verticalCenter; width: r.wide; value: (r.value - r.from) / (r.to - r.from); step: r.step
        onMoved: v => r.moved(r.from + v * (r.to - r.from)); onReleased: v => r.released(r.from + v * (r.to - r.from)) }
    Txt { anchors.verticalCenter: parent.verticalCenter; text: r.show(r.value); tone: 1; width: 74 * Theme.k; horizontalAlignment: Text.AlignRight }
}
