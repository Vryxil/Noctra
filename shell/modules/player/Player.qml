import QtQuick
import QtQuick.Effects
import QtQuick3D
import Quickshell
import Quickshell.Services.Mpris
import qs.core
import qs.design
import qs.components
import qs.services

// "Música": the record fills the room. The cover floats in real space and its
// own colours light everything else; the title is the interface.
FocusScope {
    id: p
    readonly property real presence: 0.30
    readonly property real cover: 1.0
    readonly property real k: Theme.k
    readonly property bool has: Media.present
    readonly property real side: Math.min(560 * k, height * 0.54)
    readonly property real mx: Math.max(64 * k, width * 0.075)
    readonly property real tx: mx + side + 96 * k
    Component.onCompleted: { Media.watchers++; Audio.meters++ }
    Component.onDestruction: { Media.watchers--; Audio.meters-- }
    Keys.onSpacePressed: Media.toggle()
    // Arrows walk the songs; with Shift they walk the applications that have sound.
    Keys.onRightPressed: e => e.modifiers & Qt.ShiftModifier ? Media.turn(1) : Media.next()
    Keys.onLeftPressed: e => e.modifiers & Qt.ShiftModifier ? Media.turn(-1) : Media.prev()
    Keys.onUpPressed: Audio.bump(1)
    Keys.onDownPressed: Audio.bump(-1)

    // --- the room: the cover, far out of focus -------------------------------------
    Float {
        order: 0; depth: 0; travel: 0; anchors.fill: parent; visible: art.ready
        Image { id: far; source: Media.art; visible: false; asynchronous: true; sourceSize.width: 200; smooth: true }
        MultiEffect {
            anchors.centerIn: parent; width: parent.width * 1.2; height: width
            source: far; autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 3.2; saturation: 0.35; brightness: -0.10
            opacity: 0.62
        }
        Rectangle { anchors.fill: parent
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.alpha(Theme.abyss, 0.35) } GradientStop { position: 0.45; color: Theme.alpha(Theme.abyss, 0.66) } GradientStop { position: 1; color: Theme.alpha(Theme.abyss, 0.90) } } }
        Rectangle { anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0.55; color: "transparent" } GradientStop { position: 1; color: Theme.alpha(Theme.abyss, 0.75) } } }
    }

    // --- the cover --------------------------------------------------------------------
    Float {
        id: stand
        visible: p.has
        order: 1; depth: 0; travel: 60 * p.k
        width: p.side; height: p.side; x: p.mx; y: (p.height - p.side) / 2 - 30 * p.k
        // Light behind the cover breathes with the real output level.
        Rectangle {
            id: aura
            anchors.centerIn: parent; width: p.side * 0.92; height: width; radius: p.side * 0.2; visible: false; layer.enabled: true
            color: Theme.accent
        }
        property real beat: Media.playing ? Math.min(1, Audio.peak * 1.6) : 0
        Behavior on beat { SmoothedAnimation { velocity: -1; duration: 140 } }
        Item {
            anchors.centerIn: parent; width: p.side; height: width; z: -1
            scale: 1.10 + stand.beat * 0.10; opacity: 0.55 + stand.beat * 0.35
            MultiEffect { anchors.fill: parent; source: art.ready ? near : aura; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.2; saturation: 0.5; autoPaddingEnabled: true }
        }
        Image { id: near; source: Media.art; width: p.side; height: p.side; visible: false; sourceSize.width: 160; asynchronous: true; fillMode: Image.PreserveAspectCrop }
        Loader { anchors.fill: parent; active: Theme.deep && p.has; sourceComponent: solid; anchors.margins: -p.side * 0.18 }
        Item { anchors.fill: parent; visible: !Theme.deep; Loader { anchors.fill: parent; active: parent.visible; sourceComponent: face } }
    }
    Component {
        id: face
        Item {
            width: p.side; height: p.side
            Pane { anchors.fill: parent; radius: 40 * p.k; shade: 0 ; density: 0.8; visible: Media.art === ""
                Glyph { anchors.centerIn: parent; name: "music"; size: parent.width * 0.34; weight: 1.0; color: Theme.alpha(Theme.ink, 0.22) } }
            Photo { anchors.fill: parent; source: Media.art; radius: 40 * p.k; decode: 1024; visible: Media.art !== "" }
        }
    }
    Photo { id: art; width: 8; height: 8; source: Media.art; visible: false; decode: 96 }
    // A real card in perspective: it leans toward the pointer, and turns over
    // when the track changes.
    Component {
        id: solid
        View3D {
            id: view
            environment: SceneEnvironment { backgroundMode: SceneEnvironment.Transparent; antialiasingMode: SceneEnvironment.MSAA; antialiasingQuality: SceneEnvironment.High }
            PerspectiveCamera { id: cam; z: 1000; fieldOfView: 2 * Math.atan(view.height / 2 / 1000) * 180 / Math.PI }
            property real turn: 0
            property real spin: 0
            Node {
                eulerRotation: Qt.vector3d(-Shell.pointer.y * 7, Shell.pointer.x * 11 + view.spin - 5, 0)
                z: -Math.abs(Math.sin(view.spin * Math.PI / 180)) * 120
                Model {
                    source: "#Rectangle"
                    scale: Qt.vector3d(p.side / 100, p.side / 100, 1)
                    materials: PrincipledMaterial { lighting: PrincipledMaterial.NoLighting; alphaMode: PrincipledMaterial.Blend; cullMode: Material.NoCulling
                        baseColorMap: Texture { sourceItem: tex.item; generateMipmaps: true; mipFilter: Texture.Linear } }
                }
            }
            Item { width: 0; height: 0; clip: true; Loader { id: tex; sourceComponent: face; width: p.side; height: p.side } }     // drawn only as a texture
            SequentialAnimation { id: flip
                NumberAnimation { target: view; property: "spin"; to: view.dir * -90; duration: Motion.base; easing.type: Easing.InCubic }
                PropertyAction { target: view; property: "spin"; value: view.dir * 90 }
                NumberAnimation { target: view; property: "spin"; to: 0; duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
            }
            property int dir: 1
            Connections { target: Media; function onArtChanged() { if (Shell.shown) flip.restart() } }
        }
    }

    // --- title ---------------------------------------------------------------------------
    Float {
        visible: p.has
        order: 3; depth: 0.35
        x: p.tx; width: p.width - x - p.mx; height: words.height; y: stand.y + p.side - height - 178 * p.k
        Column {
            id: words
            width: parent.width; spacing: 10 * p.k
            Txt { text: Media.album; size: Type.lead; tone: 1; visible: text !== ""; width: parent.width }
            Txt {
                text: Media.title; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; lineHeight: 0.92
                size: Math.round((text.length > 60 ? 54 : text.length > 26 ? 76 : 112) * p.k); weight: 620; font.letterSpacing: -size * 0.035
                Behavior on opacity { NumberAnimation { duration: Motion.base } }
            }
            Txt { text: Media.artist; size: Math.round(32 * p.k); weight: 500; tone: 1; width: parent.width }
        }
    }

    // --- time and transport ------------------------------------------------------------------
    Float {
        id: deck
        visible: p.has
        order: 4; depth: 0.6
        x: p.tx; width: p.width - x - p.mx; height: 150 * p.k; y: stand.y + p.side - height + 4 * p.k
        Item {
            id: line
            width: parent.width; height: 40 * p.k
            property real hold: -1
            readonly property real frac: hold >= 0 ? hold : Media.progress
            readonly property bool can: Media.length > 0 && (Media.player?.canSeek ?? false)
            Rectangle { id: rail; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: (seek.containsMouse && line.can ? 14 : 6) * p.k; radius: height / 2; color: Theme.alpha(Theme.ink, 0.14)
                Behavior on height { NumberAnimation { duration: Motion.quick; easing.type: Easing.OutCubic } }
                Rectangle { height: parent.height; radius: height / 2; width: Math.max(height, parent.width * line.frac); color: Theme.ink; visible: Media.length > 0 } }
            Txt { visible: seek.containsMouse && line.can; text: Media.clock(seek.mouseX / line.width * Media.length); size: Type.caption; tone: 1; y: -16 * p.k; x: Math.max(0, Math.min(line.width - width, seek.mouseX - width / 2)) }
            MouseArea { id: seek; anchors.fill: parent; hoverEnabled: true; enabled: line.can; cursorShape: Qt.PointingHandCursor
                function at(x) { return Math.max(0, Math.min(1, x / width)) }
                onPressed: e => line.hold = at(e.x)
                onPositionChanged: e => { if (pressed) line.hold = at(e.x) }
                onReleased: { Media.seek(line.hold); Qt.callLater(() => line.hold = -1) } }
        }
        Txt { anchors { left: parent.left; top: line.bottom; topMargin: -2 * p.k } text: Media.clock(line.frac * Media.length); tone: 1; visible: Media.length > 0 }
        Txt { anchors { right: parent.right; top: line.bottom; topMargin: -2 * p.k } text: Media.length > 0 ? "−" + Media.clock((1 - line.frac) * Media.length) : Lang.t("En directo"); tone: 2 }
        Row {
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: -14 * p.k } spacing: 6 * p.k
            Button { anchors.verticalCenter: parent.verticalCenter; glyph: "prev"; kind: "plain"; size: 60 * p.k; enabled: Media.player?.canGoPrevious ?? false; onClicked: Media.prev() }
            Button { glyph: Media.playing ? "pause" : "play"; kind: "solid"; size: 76 * p.k; enabled: Media.player?.canTogglePlaying ?? false; onClicked: Media.toggle() }
            Button { anchors.verticalCenter: parent.verticalCenter; glyph: "next"; kind: "plain"; size: 60 * p.k; enabled: Media.player?.canGoNext ?? false; onClicked: Media.next() }
        }
        Row {
            anchors { right: parent.right; bottom: parent.bottom; bottomMargin: 16 * p.k } spacing: 10 * p.k
            Button { visible: Media.player?.shuffleSupported ?? false; glyph: "shuffle"; text: Lang.t("Aleatorio"); kind: active ? "soft" : "plain"; active: Media.player?.shuffle ?? false; onClicked: Media.player.shuffle = !Media.player.shuffle }
            Button { visible: Media.player?.loopSupported ?? false; readonly property int st: Media.player?.loopState ?? 0
                glyph: st === MprisLoopState.Track ? "repeatOne" : "repeat"; text: st === MprisLoopState.Track ? Lang.t("Repetir una") : Lang.t("Repetir"); kind: active ? "soft" : "plain"; active: st !== MprisLoopState.None; onClicked: Media.cycleLoop() }
        }
    }

    // --- where it plays from, how loud ----------------------------------------------------------
    Float {
        visible: p.has
        order: 6; depth: 0.4
        x: p.mx; width: p.width - 2 * p.mx; height: 48 * p.k; y: p.height - height - 54 * p.k
        Tabs {
            id: from
            visible: Media.players.length > 1; boxed: true
            options: Media.players.map(x => ({ id: x.dbusName, text: x.identity })); value: Media.player?.dbusName
            onPicked: id => Media.pinned = Media.players.find(x => x.dbusName === id)
        }
        Txt { visible: from.visible; anchors { left: from.right; leftMargin: 14 * p.k; verticalCenter: parent.verticalCenter } text: Lang.t("Mayús + flechas"); size: Type.caption; tone: 2 }
        Txt { visible: !from.visible; anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Desde ") + (Media.player?.identity ?? ""); tone: 2 }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 16 * p.k
            // The application's own volume when it offers one; the system's otherwise.
            readonly property bool own: (Media.player?.volumeSupported ?? false) && (Media.player?.canControl ?? false)
            Txt { anchors.verticalCenter: parent.verticalCenter; text: parent.own ? Lang.t("Volumen de ") + Media.player.identity : Lang.t("Volumen"); tone: 2 }
            Slider { anchors.verticalCenter: parent.verticalCenter; width: 220 * p.k; value: parent.own ? Media.player.volume : Audio.volume; onMoved: v => { if (parent.own) Media.player.volume = v; else Audio.setVolume(v) } }
            Txt { anchors.verticalCenter: parent.verticalCenter; width: 34 * p.k; horizontalAlignment: Text.AlignRight; text: Math.round((parent.own ? Media.player.volume : Audio.volume) * 100); tone: 1 }
            Button { visible: Media.player?.canRaise ?? false; glyph: "arrow"; text: Lang.t("Abrir ") + (Media.player?.identity ?? ""); kind: "plain"; onClicked: { Media.player.raise(); Shell.close() } }
        }
    }

    // --- nothing playing --------------------------------------------------------------------------
    Float {
        visible: !p.has
        order: 1; depth: 0.3
        x: p.mx; y: p.height * 0.34; width: p.width - 2 * p.mx; height: 320 * p.k
        Column {
            spacing: 18 * p.k
            Txt { text: Lang.t("Silencio."); size: Math.round(132 * p.k); weight: 600 }
            Txt { text: Lang.t("Pon algo en cualquier reproductor y aparecerá aquí con su portada y sus controles."); size: Type.lead; tone: 1 }
            Row {
                spacing: 12 * p.k; topPadding: 16 * p.k
                Repeater {
                    model: DesktopEntries.applications.values.filter(a => !a.noDisplay && a.categories.some(c => c === "Player" || c === "Music")).slice(0, 4)
                    Button { required property var modelData; text: modelData.name; glyph: "play"; onClicked: { Shell.launch(modelData); Shell.close() } }
                }
            }
        }
    }
}
