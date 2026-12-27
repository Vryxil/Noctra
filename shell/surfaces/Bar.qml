import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs.core
import qs.design
import qs.services
import qs.components

// A line of type on a floating sheet, or resting on the wallpaper. Each status
// unfolds its own name under the pointer.
PanelWindow {
    id: w
    required property var modelData
    screen: modelData
    readonly property bool top_: Config.ui.barSide !== "abajo"
    readonly property bool auto_: Config.ui.bar === "auto"
    readonly property real tall: Theme.barTall
    readonly property real edge: Theme.barEdge
    readonly property real side: Theme.barFloats ? 14 : 0      // in line with the windows, see gaps_out in init.lua
    readonly property bool out: !auto_ || hv.hovered || tray.open || linger.running
    visible: Config.ui.bar !== "oculta"
    anchors { left: true; right: true; top: top_; bottom: !top_ }
    implicitHeight: edge + tall + Theme.barShadow
    exclusiveZone: auto_ ? 0 : Theme.barRoom
    WlrLayershell.layer: auto_ ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.namespace: "noctra-barra"
    color: "transparent"
    mask: Region { x: 0; width: w.width; height: w.out ? w.edge + w.tall : 3; y: w.top_ ? 0 : w.height - height }
    HoverHandler { id: hv; onHoveredChanged: if (!hovered) linger.restart() }
    Timer { id: linger; interval: 450 }

    readonly property var mon: Shell.onHyprland ? Hyprland.monitors.values.find(m => m.name === w.screen.name) ?? null : null
    readonly property var spaces: Shell.onHyprland ? Hyprland.workspaces.values.filter(s => s.id > 0 && s.monitor?.name === w.screen.name) : []
    readonly property var top1: ToplevelManager.activeToplevel
    readonly property string appId: top1?.activated ? top1.appId : ""
    // Reading the list keeps this live: entries are indexed after the first frame.
    readonly property var app: appId && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(appId) : null

    Item {
        id: line
        property real slip: w.out ? 0 : (w.top_ ? -1 : 1) * (w.edge + w.tall)
        x: w.side; width: parent.width - 2 * w.side; height: w.tall
        y: (w.top_ ? w.edge : w.height - w.edge - w.tall) + slip; opacity: w.out ? 1 : 0
        Behavior on slip { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
        Behavior on opacity { NumberAnimation { duration: Motion.quick } }
        BarGround { anchors.fill: parent; top_: w.top_; over: w.auto_; windowOrigin: Qt.point(0, w.top_ ? 0 : (w.screen?.height ?? 0) - w.height) }

        // --- where ----------------------------------------------------------------------------------
        Row {
            anchors { left: parent.left; leftMargin: (!Theme.barFloats ? 20 : w.spaces.length ? 6 : 18) * Theme.k; verticalCenter: parent.verticalCenter }
            spacing: 4 * Theme.k
            Item {
                id: rail
                width: pills.width; height: 28 * Theme.k; anchors.verticalCenter: parent.verticalCenter; visible: w.spaces.length > 0
                readonly property int at: w.spaces.findIndex(s => s.active)
                // One light that travels, so the eye learns which way it went.
                Rectangle { visible: rail.at >= 0; width: 44 * Theme.k; height: parent.height; radius: height / 2; color: w.spaces[rail.at]?.urgent ? Theme.alpha(Theme.crit, 0.5) : Theme.alpha(Theme.ink, 0.92)
                    x: Math.max(0, rail.at) * 30 * Theme.k; Behavior on x { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } }
                Row {
                    id: pills; spacing: 4 * Theme.k
                    Repeater {
                        model: w.spaces
                        Item {
                            id: sp
                            required property var modelData
                            readonly property bool on: modelData.active
                            readonly property int n: modelData.toplevels.values.length
                            width: on ? 44 * Theme.k : 26 * Theme.k; height: 28 * Theme.k; anchors.verticalCenter: parent.verticalCenter
                            Behavior on width { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                            Rectangle { anchors.fill: parent; radius: height / 2; color: sp.modelData.urgent && !sp.on ? Theme.alpha(Theme.crit, 0.5) : sp.on ? "transparent" : st.containsMouse ? Theme.washHover : "transparent"; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                            Txt { anchors.centerIn: parent; text: sp.modelData.name; weight: 600; color: sp.on ? Theme.abyss : sp.n ? Theme.inkSoft : Theme.inkMute }
                            Tap { id: st; anchors.fill: parent; onClicked: Shell.hypr("hl.dispatch(hl.dsp.focus({ workspace = " + sp.modelData.id + " }))"); onWheel: e => Shell.hypr('hl.dispatch(hl.dsp.focus({ workspace = "' + (e.angleDelta.y > 0 ? "m-1" : "m+1") + '" }))') }
                        }
                    }
                }
            }
            Row {
                visible: w.appId !== ""; spacing: 10 * Theme.k; leftPadding: w.spaces.length ? 12 * Theme.k : 0; anchors.verticalCenter: parent.verticalCenter
                AppIcon { entry: w.app; size: 20 * Theme.k; visible: path !== ""; anchors.verticalCenter: parent.verticalCenter }
                Txt { text: w.app?.name ?? w.appId; weight: 580 }
                Txt { readonly property string t: w.top1?.title ?? ""; text: t === (w.app?.name ?? w.appId) ? "" : t; tone: 1; width: Math.min(implicitWidth, w.width * 0.22) }
            }
        }

        // --- when, and what is playing ------------------------------------------------------------------
        Row {
            anchors.centerIn: parent; spacing: 18 * Theme.k
            Item {
                width: cl.implicitWidth; height: w.tall
                Row { id: cl; anchors.centerIn: parent; spacing: 9 * Theme.k
                    Txt { id: hm; text: Clock.time; size: Type.lead; weight: 620; font.letterSpacing: -0.2 }
                    Txt { anchors.baseline: hm.baseline; text: Lang.locale.dayName(Clock.now.getDay(), Locale.ShortFormat).replace(".", "") + " " + Clock.now.getDate(); tone: 1 } }
                Tap { anchors.fill: parent; onClicked: Shell.toggle("dashboard") }
            }
            Item {
                visible: Media.playing; width: nw.implicitWidth; height: w.tall
                Row { id: nw; anchors.verticalCenter: parent.verticalCenter; spacing: 10 * Theme.k
                    ClippingRectangle { width: 26 * Theme.k; height: width; radius: 8 * Theme.k; color: Theme.overlay; anchors.verticalCenter: parent.verticalCenter; visible: Media.art !== ""; Image { anchors.fill: parent; source: Media.art; sourceSize: Qt.size(64, 64); fillMode: Image.PreserveAspectCrop; asynchronous: true } }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: Media.title; tone: 1; width: Math.min(implicitWidth, w.width * 0.14) } }
                Tap { anchors.fill: parent; onClicked: Shell.toggle("player"); onWheel: e => Audio.bump(e.angleDelta.y > 0 ? 1 : -1) }
            }
        }

        // --- how ----------------------------------------------------------------------------------------
        component Status: Item {
            id: s
            property string glyph
            property string text
            property string label                  // shown only while pointed at
            property color tint: Theme.inkSoft
            signal go()
            signal wheel(int d)
            height: w.tall; width: r.implicitWidth + 18 * Theme.k
            Behavior on width { NumberAnimation { duration: Motion.base; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
            clip: true
            Rectangle { anchors { fill: parent; topMargin: 6 * Theme.k; bottomMargin: 6 * Theme.k } radius: height / 2; color: tp.containsMouse ? Theme.washHover : "transparent"; Behavior on color { ColorAnimation { duration: Motion.quick } } }
            Row { id: r; x: 9 * Theme.k; anchors.verticalCenter: parent.verticalCenter; spacing: 7 * Theme.k
                Glyph { name: s.glyph; size: 19 * Theme.k; color: tp.containsMouse ? Theme.ink : s.tint; anchors.verticalCenter: parent.verticalCenter }
                Txt { visible: text !== ""; text: tp.containsMouse && s.label ? s.label : s.text; weight: 540; anchors.verticalCenter: parent.verticalCenter } }
            Tap { id: tp; anchors.fill: parent; onClicked: s.go(); onWheel: e => s.wheel(e.angleDelta.y > 0 ? 1 : -1) }
        }
        Row {
            anchors { right: parent.right; rightMargin: (Theme.barFloats ? 6 : 14) * Theme.k; verticalCenter: parent.verticalCenter }
            Row {
                id: tray                       // NetworkManager's own applet would repeat the network a few pixels away
                property bool open: false
                spacing: 2 * Theme.k; rightPadding: 8 * Theme.k; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: SystemTray.items.values.filter(i => i.status !== Status.Passive && !(Net.available && /^(nm-applet|nm-tray|network-?manager)/i.test(i.id)))
                    Item {
                        id: ti
                        required property var modelData
                        width: 32 * Theme.k; height: w.tall
                        Image { anchors.centerIn: parent; width: 19 * Theme.k; height: width; sourceSize: Qt.size(40, 40); source: ti.modelData.icon; opacity: tt.containsMouse ? 1 : 0.8 }
                        QsMenuAnchor { id: menu; menu: ti.modelData.menu; anchor.item: ti; anchor.edges: w.top_ ? Edges.Bottom : Edges.Top; anchor.gravity: w.top_ ? Edges.Bottom : Edges.Top; onVisibleChanged: tray.open = visible }
                        Tap { id: tt; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: e => { if (e.button === Qt.MiddleButton) ti.modelData.secondaryActivate(); else if ((e.button === Qt.RightButton || ti.modelData.onlyMenu) && ti.modelData.hasMenu) menu.open(); else ti.modelData.activate() }
                            onWheel: e => ti.modelData.scroll(e.angleDelta.y / 120, false) }
                    }
                }
            }
            Status { visible: Notices.unread > 0 || Notices.dnd; glyph: Notices.dnd ? "bellOff" : "bell"; text: Notices.unread > 0 ? Notices.unread + "" : ""; label: Notices.dnd ? Lang.t("No molestar") : ""; tint: Notices.dnd ? Theme.inkMute : Theme.accent; onGo: Shell.toggle("notifications") }
            Status { visible: Net.available; glyph: Net.glyph; label: Net.label; onGo: Shell.open("settings", { page: "red" }) }
            Status { visible: Blue.on; glyph: Blue.linked.length ? "headphones" : "bluetooth"; label: Blue.label; onGo: Shell.open("settings", { page: "bluetooth" }) }
            Status { visible: Audio.hasSink; glyph: Audio.glyph; label: Audio.muted ? Lang.t("Silencio") : Math.round(Audio.volume * 100) + Lang.t(" %"); onGo: Audio.toggleMute(); onWheel: d => Audio.bump(d) }
            Status { visible: Energy.hasBattery; glyph: Energy.charging ? "bolt" : "leaf"; tint: Energy.level < 0.15 && !Energy.charging ? Theme.crit : Theme.inkSoft; text: Math.round(Energy.level * 100) + Lang.t(" %"); label: Energy.remaining; onGo: Shell.toggle("power") }
        }
    }
}
