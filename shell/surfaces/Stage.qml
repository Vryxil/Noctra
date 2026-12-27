import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services
import qs.components
import qs.modules.dashboard
import qs.modules.launcher
import qs.modules.notifications
import qs.modules.player
import qs.modules.clipboard
import qs.modules.gallery
import qs.modules.performance
import qs.modules.power
import qs.modules.settings

// The one place where modules happen. The desktop recedes, a module arrives
// in layers, and nothing of it stays in memory once it leaves.
PanelWindow {
    id: w
    screen: Shell.screen
    visible: Shell.active !== "" || veil.opacity > 0.004
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-escena"
    WlrLayershell.keyboardFocus: Shell.active !== "" && !Shell.asked ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    property string current: ""
    readonly property var parts: ({ dashboard: cDashboard, launcher: cLauncher, notifications: cNotifications, player: cPlayer, clipboard: cClipboard, wallpapers: cGallery, performance: cPerformance, power: cPower, settings: cSettings })
    Component { id: cDashboard; Dashboard {} }
    Component { id: cLauncher; Launcher {} }
    Component { id: cNotifications; Notifications {} }
    Component { id: cPlayer; Player {} }
    Component { id: cClipboard; Clipboard {} }
    Component { id: cGallery; Gallery {} }
    Component { id: cPerformance; Performance {} }
    Component { id: cPower; Power {} }
    Component { id: cSettings; Settings {} }
    readonly property var mod: host.item
    Connections {
        target: Shell
        function onActiveChanged() {
            if (Shell.active === "") { Shell.shown = false; drop.interval = Motion.quick + 40; drop.restart() }
            else if (w.current === "" || w.current === Shell.active) { drop.stop(); w.current = Shell.active; Shell.shown = true }
            else { Shell.shown = false; drop.interval = Motion.quick; drop.restart() }
        }
    }
    Timer { id: drop; onTriggered: { w.current = Shell.active; if (Shell.active !== "") Shell.shown = true; else gc() } }

    ShaderEffect {
        id: veil
        anchors.fill: parent
        readonly property bool on: Shell.active !== ""
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: veil.on ? Motion.base : Motion.quick; easing.type: Easing.OutCubic } }
        property real presence: w.mod?.presence ?? 0.55
        property real cover: w.mod?.cover ?? 0.94
        property real glow: Theme.dark ? 1 : 0.3
        property vector2d size: Qt.vector2d(width, height)
        property vector2d light: Qt.vector2d(Theme.light.x, Theme.light.y)
        property color abyss: Theme.abyss
        property color glowA: Theme.accent
        property color glowB: Theme.second
        property var backdrop: back
        fragmentShader: "../shaders/veil.frag.qsb"
        Behavior on presence { NumberAnimation { duration: Motion.base } }
        Behavior on cover { NumberAnimation { duration: Motion.base } }
    }
    Image { id: back; source: Theme.backdrop; visible: false; smooth: true }

    MouseArea { anchors.fill: parent; onClicked: Shell.close() }

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.close()
        Loader {
            id: host
            anchors.fill: parent
            focus: true
            active: w.current !== ""
            sourceComponent: active ? w.parts[w.current] : null
            onLoaded: item.forceActiveFocus()
        }
    }

    HoverHandler {
        id: hover
        enabled: Theme.deep
        onPointChanged: { eased.tx = (point.position.x / w.width - 0.5) * 2; eased.ty = (point.position.y / w.height - 0.5) * 2 }
    }
    QtObject {
        id: eased
        property real tx: 0
        property real ty: 0
        property real x: tx
        property real y: ty
        Behavior on x { SmoothedAnimation { velocity: -1; duration: 420 } }
        Behavior on y { SmoothedAnimation { velocity: -1; duration: 420 } }
        onXChanged: Shell.pointer = Qt.point(x, y)
        onYChanged: Shell.pointer = Qt.point(x, y)
    }
}
