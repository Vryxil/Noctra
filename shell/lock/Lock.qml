import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.core
import qs.services

// Real session lock (ext-session-lock-v1): the compositor hides everything
// and only gives the session back when PAM says yes.
Item {
    id: root
    property string typed: ""             // never leaves memory; wiped on every attempt
    property string note: ""
    property bool bad: false
    property bool busy: pam.active
    property bool awake: false            // someone is here: the poster becomes a door
    signal refused()
    onAwakeChanged: if (awake) rest.restart()

    WlSessionLock {
        id: lock
        locked: Shell.locked
        onSecureChanged: Shell.secure = secure
        onLockedChanged: if (!locked && Shell.locked) Shell.locked = false
        WlSessionLockSurface { id: face; color: "black"; View { anchors.fill: parent; door: root; screen: face.screen } }
    }
    Connections { target: Shell; function onLockedChanged() { root.typed = ""; root.note = ""; root.bad = false; root.awake = false; if (Shell.locked) Sounds.play("sesion"); else pam.abort() } }

    // "login" ships with Arch's pambase and follows whatever the user has set
    // up in system-auth: password, fingerprint, faillock.
    PamContext {
        id: pam
        config: "login"
        onResponseRequiredChanged: if (responseRequired) { root.given = true; respond(root.typed); root.typed = "" }
        onPamMessage: { root.heard = true; if (message && !responseRequired) root.note = message }
        onCompleted: r => {
            root.heard = true
            root.typed = ""
            if (r === PamResult.Success) { root.note = ""; Shell.locked = false; return }
            root.bad = true
            root.note = r === PamResult.MaxTries ? Lang.t("Demasiados intentos. Espera un momento.") : root.note && !/password|contrase/i.test(root.note) ? root.note : Lang.t("No es correcta")
            root.refused(); Sounds.play("critico")
            Hypr.refresh()
        }
        onError: e => { root.typed = ""; root.bad = true; root.note = Lang.t("PAM no pudo comprobarla: ") + PamError.toString(e); root.refused() }
    }
    function submit() { if (typed === "" || pam.active) return; bad = false; note = ""; vigil.again = false; ask() }
    function ask() { heard = false; given = false; vigil.since = Date.now(); if (!pam.start()) { typed = ""; bad = true; note = Lang.t("PAM no está disponible"); refused() } }

    // The check runs in a copy of the shell, and a copy made at a bad moment never
    // says a word: unwatched, the right password would wait for ever. The first
    // silence is asked again, unseen; a longer one gives the field back.
    property bool heard: false            // it has spoken, so it is alive
    property bool given: false            // it has the password
    onHeardChanged: if (heard && vigil.again && Date.now() - vigil.since > vigil.first) vigil.first = 15000      // slow by nature, not stuck
    Timer {
        id: vigil
        property bool again: false
        property real since: 0
        property int first: 3000
        running: pam.active
        interval: root.given ? 20000 : root.heard ? 40000 : again ? 15000 : first
        onTriggered: {
            pam.abort()
            if (!root.heard && !again) { again = true; root.ask(); return }
            root.typed = ""; root.bad = true; root.note = Lang.t("No hubo respuesta. Prueba otra vez."); root.refused()
        }
    }
    function type(t) { if (pam.active) return; bad = false; note = ""; awake = true; typed += t; rest.restart() }
    // Before the password is handed over, leaving is free; after, the verdict is waited for.
    function erase(all) { if (all && pam.active && !given) pam.abort(); typed = all ? "" : typed.slice(0, -1); bad = false; note = ""; rest.restart() }
    Timer { id: rest; interval: 20000; onTriggered: { root.typed = ""; root.awake = false; root.note = ""; root.bad = false } }
    readonly property bool caps: Hypr.devices.keyboards?.some(k => k.capsLock) ?? false
}
