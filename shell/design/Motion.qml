pragma Singleton
import QtQuick
import Quickshell
import qs.core

// Everything arrives from depth and comes to rest without bouncing. Exits are
// roughly half as long as entrances. Nothing loops unless it is live data.
Singleton {
    readonly property real k: Config.ui.effects === "reducido" ? Math.min(Config.ui.motion, 0.35) : Config.ui.motion
    readonly property bool still: k <= 0
    readonly property int instant: 90 * k
    readonly property int quick: 170 * k
    readonly property int base: 280 * k
    readonly property int slow: 520 * k
    readonly property int drift: 900 * k         // colour and light
    readonly property int step: 32 * k           // stagger between depth layers

    readonly property list<real> settle: [0.16, 1.0, 0.30, 1.0, 1, 1]
    readonly property list<real> glide: [0.45, 0.0, 0.15, 1.0, 1, 1]
    readonly property list<real> leave: [0.40, 0.0, 1.0, 0.60, 1, 1]
}
