import QtQuick
import QtQuick.Window

// NOCTRA at the front door. The same gesture as the lock screen: a poster at
// rest, a door at the first key. SDDM does every bit of the authentication.
Rectangle {
    id: root
    width: 1920; height: 1080
    color: config.cVoid
    readonly property real k: Math.max(0.6, Math.min(width / 1920, height / 1080))
    readonly property real mx: Math.max(56 * k, width * 0.055)
    readonly property bool main: typeof primaryScreen === "undefined" || primaryScreen
    // The language chosen in NOCTRA or, following the system, the one it greets in.
    readonly property bool en: config.lang ? config.lang === "en" : !/^(C|POSIX|es|ca|gl|eu|ast)/.test(Qt.locale().name)
    readonly property var here: Qt.locale().name.startsWith(en ? "en" : "es") ? Qt.locale() : Qt.locale(en ? "en_US" : "es_ES")
    function t(es, english) { return en ? english : es }
    property date now: new Date()
    property bool awake: false
    property string note: ""
    property bool bad: false
    property bool busy: false
    property int session: sessionModel.lastIndex
    property string user: userModel.lastUser
    readonly property var curve: [0.16, 1, 0.3, 1, 1, 1]
    property real o: awake ? 1 : 0
    Behavior on o { NumberAnimation { duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curve } }
    Timer { running: true; repeat: true; triggeredOnStart: true; interval: 1000; onTriggered: { const d = new Date(); if (d.getMinutes() !== root.now.getMinutes() || d.getHours() !== root.now.getHours()) root.now = d } }

    function submit() { if (busy || user === "") return; busy = true; bad = false; note = ""; sddm.login(user, pass.text, session) }
    Connections {
        target: sddm
        function onLoginFailed() { root.busy = false; root.bad = true; root.note = root.t("No es correcta", "Wrong password"); pass.text = ""; no.restart(); pass.forceActiveFocus() }
        function onLoginSucceeded() { root.note = ""; leave.start() }
        function onInformationMessage(message) { root.note = message }
    }

    component T: Text {
        property int size: 15
        property int weight: size > 24 ? 560 : 440
        font { family: config.fontText || "Mona Sans"; pixelSize: Math.round(size * root.k); weight: weight; letterSpacing: size > 40 ? -size * root.k * 0.035 : 0 }
        color: config.cInk
        renderType: size >= 60 ? Text.CurveRendering : Text.QtRendering
    }
    component Act: Item {
        id: a
        property string text
        property color tone: config.cInk
        signal go()
        activeFocusOnTab: true
        implicitWidth: at.implicitWidth + 40 * root.k; implicitHeight: 44 * root.k
        Rectangle { anchors.fill: parent; radius: height / 2; color: config.cInk; opacity: am.pressed ? 0.2 : am.containsMouse || a.activeFocus ? 0.13 : 0.06; Behavior on opacity { NumberAnimation { duration: 170 } } }
        T { id: at; anchors.centerIn: parent; text: a.text; weight: 540; color: a.tone }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: a.go() }
        Keys.onReturnPressed: go()
        Keys.onSpacePressed: go()
    }

    Image { id: photo; anchors.fill: parent; source: config.background; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: status === Image.Ready ? 1 : 0; scale: 1.04 + 0.04 * root.o; Behavior on opacity { NumberAnimation { duration: 700 } } }
    Item {
        anchors.fill: parent; opacity: root.o
        Image { anchors.fill: parent; source: config.backdrop; fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true }
        Rectangle { anchors.fill: parent; color: config.cVoid; opacity: 0.68 }
    }
    Rectangle { anchors.fill: parent; opacity: 1 - root.o; gradient: Gradient { GradientStop { position: 0.35; color: "transparent" } GradientStop { position: 1; color: Qt.alpha(config.cVoid, 0.72) } } }

    // Every screen shows the hour; only the main one has the door.
    Item {
        readonly property real big: Math.min(root.width * 0.27, root.height * 0.46)
        x: root.mx - big * 0.03; y: (root.height - ch.implicitHeight - 118 * root.k) * (1 - root.o) + 40 * root.k * root.o
        transformOrigin: Item.TopLeft; scale: 1 - 0.62 * root.o
        T { id: ch; text: Qt.formatTime(root.now, "HH:mm"); size: parent.big / root.k; weight: 580; lineHeight: 0.8; font.letterSpacing: -parent.big * 0.048 }
    }
    Column {
        x: root.mx; anchors { bottom: parent.bottom; bottomMargin: 52 * root.k } spacing: 2 * root.k
        T { size: 26; weight: 540; text: { const s = root.here.toString(root.now, root.en ? "dddd, MMMM d" : "dddd, d 'de' MMMM"); return s.charAt(0).toUpperCase() + s.slice(1) } }
        T { size: 18; color: config.cInkSoft; text: sddm.hostName }
    }

    FocusScope {
        id: door
        anchors.fill: parent; visible: root.main; focus: true
        MouseArea { anchors.fill: parent; onClicked: { root.awake = true; pass.forceActiveFocus() } }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: root.height * 0.38 + (1 - root.o) * 50 * root.k; width: 460 * root.k; spacing: 22 * root.k; opacity: root.o
            T { visible: users.count <= 1 || root.user !== ""; anchors.horizontalCenter: parent.horizontalCenter; size: 44; text: root.t("Hola", "Hello") + (root.user ? ", " + (users.real[root.user] || root.user) : "") }
            // More than one person: their names, side by side.
            Row {
                visible: users.count > 1 && users.count <= 6; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8 * root.k
                Repeater { model: userModel; Act { required property string name; required property string realName; text: realName || name; tone: root.user === name ? config.cInk : config.cInkMute; onGo: { root.user = name; pass.text = ""; pass.forceActiveFocus() } } }
            }
            Rectangle {
                visible: users.count === 0 || users.count > 6; width: parent.width; height: 60 * root.k; radius: height / 2; color: Qt.alpha(config.cSurface, 0.7)
                TextInput { id: who; anchors { fill: parent; leftMargin: 28 * root.k; rightMargin: 28 * root.k } verticalAlignment: TextInput.AlignVCenter; color: config.cInk; font { family: config.fontText; pixelSize: 18 * root.k } text: root.user; onTextEdited: root.user = text; onAccepted: pass.forceActiveFocus(); KeyNavigation.tab: pass }
                T { visible: who.text === ""; anchors.centerIn: parent; text: root.t("Usuario", "User"); size: 18; color: config.cInkMute }
            }
            Rectangle {
                id: cap
                width: parent.width; height: 72 * root.k; radius: height / 2
                color: root.bad ? Qt.tint(Qt.alpha(config.cSurface, 0.8), Qt.alpha(config.cCrit, 0.25)) : Qt.alpha(config.cSurface, 0.72)
                Behavior on color { ColorAnimation { duration: 280 } }
                transform: Translate { id: shove }
                SequentialAnimation { id: no; NumberAnimation { target: shove; property: "x"; to: -14 * root.k; duration: 60 } NumberAnimation { target: shove; property: "x"; to: 10 * root.k; duration: 80 } NumberAnimation { target: shove; property: "x"; to: 0; duration: 180; easing.type: Easing.OutCubic } }
                // The real field stays invisible: what is seen are only marks.
                TextInput {
                    id: pass
                    anchors.fill: parent; focus: true; echoMode: TextInput.Password; opacity: 0; enabled: !root.busy; cursorDelegate: Item {}
                    onTextEdited: { root.awake = true; root.bad = false; root.note = "" }
                    onAccepted: root.submit()
                    Keys.onEscapePressed: { text = ""; root.awake = false }
                    // At rest any key opens the door. Enter, space and the like do only that;
                    // a letter is already the first of the password.
                    Keys.onPressed: e => {
                        const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                        if (!root.awake) { root.awake = true; e.accepted = !(e.text > " ") }
                        else if (enter && (e.isAutoRepeat || text === "" && root.o < 1)) e.accepted = true      // still the same press
                    }
                }
                T { visible: pass.text === ""; anchors.centerIn: parent; text: root.busy ? root.t("Entrando", "Signing in") : root.t("Contraseña", "Password"); size: 18; color: config.cInkMute }
                // A long password makes its marks close up; they never leave the field.
                Row { id: marks; anchors.centerIn: parent; spacing: pitch - dot; opacity: root.busy ? 0.4 : 1
                    readonly property real pitch: Math.min(24 * root.k, (cap.width - 152 * root.k) / Math.max(1, count.count))
                    readonly property real dot: pitch * 0.54
                    Repeater { id: count; model: Math.min(40, pass.text.length); Rectangle { width: marks.dot; height: width; radius: width / 2; color: config.cInk; scale: 0; Component.onCompleted: scale = 1; Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } } } } }
                Rectangle { visible: pass.text !== "" && !root.busy; anchors { right: parent.right; rightMargin: 10 * root.k; verticalCenter: parent.verticalCenter } width: 52 * root.k; height: width; radius: width / 2; color: config.cInk
                    Canvas { anchors.centerIn: parent; width: 22 * root.k; height: width; onPaint: { const c = getContext("2d"), u = width / 24; c.strokeStyle = config.cVoid; c.lineWidth = 2 * u; c.lineCap = c.lineJoin = "round"; c.beginPath(); c.moveTo(9 * u, 5.5 * u); c.lineTo(15.5 * u, 12 * u); c.lineTo(9 * u, 18.5 * u); c.stroke() } } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submit() } }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; weight: 540; text: root.note || (keyboard.capsLock ? root.t("Bloq Mayús está activado", "Caps Lock is on") : ""); color: root.bad ? config.cCrit : config.cInkSoft }
        }
        // --- the rest of the room ---------------------------------------------------------------
        Row {
            anchors { right: parent.right; rightMargin: root.mx; bottom: parent.bottom; bottomMargin: 48 * root.k } spacing: 8 * root.k
            Act { visible: sessions.count > 0; text: sessions.names[root.session] || root.t("Sesión", "Session"); onGo: root.session = (root.session + 1) % sessions.count }
            Act { visible: keyboard.layouts.length > 1; text: keyboard.layouts.length > 1 ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""; onGo: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length }
            Act { visible: sddm.canSuspend; text: root.t("Suspender", "Suspend"); onGo: sddm.suspend() }
            Act { visible: sddm.canReboot; text: root.t("Reiniciar", "Restart"); onGo: sddm.reboot() }
            Act { visible: sddm.canPowerOff; text: root.t("Apagar", "Shut down"); onGo: sddm.powerOff() }
        }
    }
    // SDDM's models expose their names only to delegates.
    Item { id: sessions; property var names: ({}); property int count: srep.count; Repeater { id: srep; model: sessionModel; Item { required property int index; required property string name; Component.onCompleted: { const n = sessions.names; n[index] = name; sessions.names = Object.assign({}, n); if (root.session < 0) root.session = 0 } } } }
    Item { id: users; property var real: ({}); property int count: urep.count; Repeater { id: urep; model: userModel; Item { required property string name; required property string realName; Component.onCompleted: { const n = users.real; n[name] = realName; users.real = Object.assign({}, n); if (root.user === "") root.user = name } } } }
    Rectangle { id: shade; anchors.fill: parent; color: config.cVoid; opacity: 0; NumberAnimation { id: leave; target: shade; property: "opacity"; to: 1; duration: 420 } }
    Component.onCompleted: { if (main) pass.forceActiveFocus() }
}
