import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.core
import qs.design
import qs.services
import qs.components

// An application wants to act as administrator: polkit asks for the password
// here. The word goes from the field to polkit's own helper and nowhere else.
PanelWindow {
    id: w
    readonly property real k: Theme.k
    readonly property var flow: seat.item?.flow ?? null
    property var what: ({})                     // what is asked, kept while the sheet leaves
    property bool lit: false
    property bool busy: false                   // handed over, waiting for the verdict
    property bool bad: false
    property string note: ""
    readonly property bool secret: !(flow?.responseVisible ?? false)

    property ShellScreen where: null
    screen: where ?? Quickshell.screens[0] ?? null
    visible: flow !== null || veil.opacity > 0.004
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "noctra-permiso"
    WlrLayershell.keyboardFocus: flow ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    Binding { target: Shell; property: "signing"; value: w.flow !== null }
    Component.onDestruction: Shell.keeper = false

    // --- the seat ------------------------------------------------------------------------------
    // One program per session may ask. If another took the seat first, it is
    // told to leave and we sit down; Ajustes → Energía y bloqueo gives it back.
    LazyLoader { id: seat; active: true; PolkitAgent { path: "/org/noctra/PolicyKit1/AuthenticationAgent" } }
    readonly property bool seated: seat.item?.isRegistered ?? false
    onSeatedChanged: { Shell.keeper = seated; if (seated) claim.stop() }
    Timer {
        id: claim
        property int tries: 0
        interval: 1500; running: true
        onTriggered: {
            if (w.seated) return
            Engine.call("polkit.relieve", {}, left => {
                if (left.length) console.info("polkit: NOCTRA releva a " + left.join(", "))
                if (++tries > 4) { console.warn("polkit: otro programa atiende ya las peticiones de permiso"); return }
                seat.active = false; seat.active = true
                interval = 2000 * tries; restart()
            }, () => restart())
        }
    }

    // --- the conversation ------------------------------------------------------------------------
    onFlowChanged: flow ? begin() : leave()
    function begin() {
        const f = flow
        if (!lit) where = Shell.focusedScreen()
        what = { message: words(f.message), icon: f.iconName, action: f.actionId, people: [...f.identities].map(i => ({ id: i.string, text: i.displayName || i.string })), person: f.selectedIdentity?.string ?? "" }
        field.clear(); busy = false; bad = false; note = ""; pieces = []
        Hypr.refresh()
        lit = true
        Qt.callLater(() => field.forceActiveFocus())
    }
    // The commonest of all requests has no Spanish of its own in polkit.
    function words(s) {
        const run = s.match(/^Authentication is needed to run .(.+). as the super user$/)
        return run ? Lang.t("Para ejecutar %1 como administrador", run[1]) : s
    }
    // PAM tells things in pieces: "locked due to 3 failed logins", "(10 minutes left to unlock)".
    property var pieces: []
    function told() {
        const s = pieces.join(" "), wait = /unlock|desbloque/i.test(s) && s.match(/(\d+) min/)
        return wait ? Lang.t("Demasiados intentos. Vuelve a probar en %1 min", wait[1]) : s
    }
    function leave() { field.clear(); busy = false; lit = false }
    function submit() {
        if (!flow || busy || field.text === "") return
        busy = true; bad = false; note = ""; pieces = []
        hand()
    }
    // A fingerprint reader may still have the turn: the word waits for its own.
    function hand() { if (busy && flow?.isResponseRequired && field.text !== "") { flow.submit(field.text); field.clear() } }
    function cancel() { flow ? flow.cancelAuthenticationRequest() : leave() }
    function become(id) {
        const i = [...(flow?.identities ?? [])].find(i => i.string === id)
        if (!i || busy) return
        what = Object.assign({}, what, { person: id }); field.clear(); bad = false; note = ""
        flow.selectedIdentity = i; field.forceActiveFocus()
    }
    readonly property bool usual: /^\s*$|passwo?r?d|contrase|clave|mot de passe|passwort|senha/i.test(flow?.inputPrompt ?? "")
    Connections {
        target: w.flow
        function onIsResponseRequiredChanged() { w.hand() }
        function onAuthenticationFailed() {
            w.busy = false; w.bad = true; field.clear()
            w.note = w.told() || Lang.t("No es correcta"); w.pieces = []
            no.restart(); Sounds.play("critico"); Hypr.refresh()
        }
        function onSupplementaryMessageChanged() { if (w.flow?.supplementaryMessage) { w.pieces = [...w.pieces, w.flow.supplementaryMessage]; w.note = w.told(); w.bad = w.flow.supplementaryIsError || /unlock|desbloque|failed logins/i.test(w.pieces.join(" ")) } }
    }
    readonly property bool caps: Hypr.devices.keyboards?.some(k => k.capsLock) ?? false

    // --- the room ---------------------------------------------------------------------------------
    Rectangle { id: veil; anchors.fill: parent; color: Theme.abyss; opacity: w.lit ? 0.62 : 0; Behavior on opacity { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick } } }
    // A click outside is not a no: it only brings the keyboard back.
    MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }

    Pane {
        id: sheet
        width: Math.min(w.width - 64 * w.k, 500 * w.k); height: body.height + 64 * w.k
        anchors.centerIn: parent; anchors.verticalCenterOffset: (1 - o) * 26 * w.k
        radius: Theme.rLarge; density: Math.max(0.86, Config.ui.density); glow: 0.18; depth: 60 * w.k; shade: 0.6
        property real o: w.lit ? 1 : 0
        opacity: o; scale: 0.975 + 0.025 * o
        Behavior on o { NumberAnimation { duration: w.lit ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: w.lit ? Motion.settle : Motion.leave } }
        MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }

        // Three layers, a step apart.
        component Layer: Item {
            property int nth: 0
            property real r: w.lit ? 1 : 0
            width: body.width; height: childrenRect.height
            opacity: r; transform: Translate { y: (1 - r) * 14 * w.k }
            Behavior on r { SequentialAnimation { PauseAnimation { duration: w.lit ? nth * Motion.step : 0 } NumberAnimation { duration: w.lit ? Motion.base : Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } }
        }
        FocusScope {
            anchors.fill: parent; focus: true
            Keys.onEscapePressed: w.cancel()
            Column {
                id: body
                x: 34 * w.k; y: 32 * w.k; width: parent.width - 68 * w.k; spacing: 20 * w.k
                Layer {
                    nth: 0
                    Item {
                        id: badge
                        readonly property bool known: !!w.what.icon && Quickshell.iconPath(w.what.icon, true) !== ""
                        width: 54 * w.k; height: width
                        AppIcon { visible: badge.known; anchors.fill: parent; size: parent.width; name: w.what.icon ?? ""; entry: null }
                        Rectangle { visible: !badge.known; anchors.fill: parent; radius: width / 2; color: Theme.alpha(Theme.accent, 0.22); Glyph { anchors.centerIn: parent; name: "key"; size: 26 * w.k; color: Theme.accentSoft } }
                    }
                    Column {
                        anchors { left: badge.right; leftMargin: 18 * w.k; right: parent.right } spacing: 6 * w.k
                        Txt { width: parent.width; text: Lang.t("Hace falta tu permiso"); size: Type.title }
                        Txt { width: parent.width; text: w.what.message ?? ""; tone: 1; wrapMode: Text.Wrap; maximumLineCount: 5; lineHeight: 1.15 }
                    }
                }
                Layer {
                    nth: 1; visible: (w.what.people?.length ?? 0) > 1
                    Tabs { options: w.what.people ?? []; value: w.what.person; enabled: !w.busy; onPicked: id => w.become(id) }
                }
                Layer {
                    nth: 2
                    Item {
                        id: cap
                        width: parent.width; height: 60 * w.k
                        transform: Translate { id: shove }
                        SequentialAnimation { id: no; NumberAnimation { target: shove; property: "x"; to: -12 * w.k; duration: 60 } NumberAnimation { target: shove; property: "x"; to: 9 * w.k; duration: 80 } NumberAnimation { target: shove; property: "x"; to: 0; duration: 180; easing.type: Easing.OutCubic } }
                        Rectangle { anchors.fill: parent; radius: height / 2; color: w.bad ? Theme.alpha(Theme.crit, 0.18) : field.activeFocus ? Theme.washHover : Theme.wash; Behavior on color { ColorAnimation { duration: Motion.quick } } }
                        // A real field, so that dead keys, pasting and input methods work; what is seen are the marks.
                        TextInput {
                            id: field
                            anchors { fill: parent; leftMargin: 26 * w.k; rightMargin: 26 * w.k } focus: true
                            verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter; clip: true
                            echoMode: w.secret ? TextInput.NoEcho : TextInput.Normal
                            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | (w.secret ? Qt.ImhHiddenText : 0)
                            color: Theme.ink; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; cursorVisible: false; cursorDelegate: Item {}
                            font { family: Type.text; pixelSize: Type.lead; weight: 500 }
                            readOnly: w.busy
                            onTextEdited: { w.bad = false; w.note = "" }
                            onAccepted: w.submit()
                            Keys.onPressed: e => { if (e.key === Qt.Key_CapsLock) Qt.callLater(Hypr.refresh); e.accepted = false }
                        }
                        Txt { visible: field.length === 0 && !w.busy; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 52 * w.k); size: Type.lead; tone: 2
                            text: !w.usual ? w.flow.inputPrompt.replace(/\s*:\s*$/, "") : (w.what.people?.length ?? 0) > 1 ? Lang.t("Contraseña") : Lang.t("Contraseña de %1", w.what.people?.[0]?.text ?? "") }
                        Row {
                            id: marks
                            visible: w.secret || w.busy
                            readonly property real pitch: Math.min(22 * w.k, (cap.width - 60 * w.k) / Math.max(1, count.count))
                            readonly property real dot: pitch * 0.54
                            anchors.centerIn: parent; spacing: pitch - dot; opacity: w.busy ? 0.4 : 1
                            Repeater { id: count; model: Math.min(40, field.length || (w.busy ? 5 : 0))
                                Rectangle { width: marks.dot; height: width; radius: width / 2; color: Theme.ink; scale: 0; Component.onCompleted: scale = 1; Behavior on scale { NumberAnimation { duration: Motion.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } } } }
                            SequentialAnimation on opacity { running: w.busy && !Motion.still; loops: Animation.Infinite; NumberAnimation { to: 0.9; duration: 380 } NumberAnimation { to: 0.3; duration: 380 } }
                        }
                    }
                    Txt { anchors { top: cap.bottom; topMargin: 8 * w.k } width: parent.width; height: Math.max(22 * w.k, implicitHeight); horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; weight: 540; color: w.bad ? Theme.crit : Theme.inkSoft
                        text: w.note || (w.caps ? Lang.t("Bloq Mayús está activado") : w.busy ? Lang.t("Comprobando") : "") }
                }
                Layer {
                    nth: 3
                    // The name polkit gives to the permission: small, for whoever wants to be sure.
                    Txt { height: Theme.control; width: parent.width - acts.width - 16 * w.k; text: w.what.action ?? ""; size: Type.caption; tone: 2; elide: Text.ElideMiddle }
                    Row {
                        id: acts
                        anchors.right: parent.right; spacing: 8 * w.k
                        Button { text: Lang.t("Cancelar"); onClicked: w.cancel() }
                        Button { kind: "solid"; text: Lang.t("Autorizar"); enabled: field.length > 0 && !w.busy; onClicked: w.submit() }
                    }
                }
            }
        }
    }
}
