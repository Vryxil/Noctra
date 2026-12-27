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

    WlSessionLock {
        id: lock
        locked: Shell.locked
        onSecureChanged: Shell.secure = secure
        onLockedChanged: if (!locked && Shell.locked) Shell.locked = false
        WlSessionLockSurface { color: "black"; View { anchors.fill: parent; door: root; screen: parent?.screen ?? null } }
    }
    Connections { target: Shell; function onLockedChanged() { root.typed = ""; root.note = ""; root.bad = false; root.awake = false; if (Shell.locked) Sounds.play("sesion"); else pam.abort() } }

    // "login" ships with Arch's pambase and follows whatever the user has set
    // up in system-auth: password, fingerprint, faillock.
    PamContext {
        id: pam
        config: "login"
        onResponseRequiredChanged: if (responseRequired) { respond(root.typed); root.typed = "" }
        onPamMessage: if (message && !responseRequired) root.note = message
        onCompleted: r => {
            root.typed = ""
            if (r === PamResult.Success) { root.note = ""; Shell.locked = false; return }
            root.bad = true
            root.note = r === PamResult.MaxTries ? Lang.t("Demasiados intentos. Espera un momento.") : root.note && !/password|contrase/i.test(root.note) ? root.note : Lang.t("No es correcta")
            root.refused(); Sounds.play("critico")
            Hypr.refresh()
        }
        onError: e => { root.typed = ""; root.bad = true; root.note = Lang.t("PAM no pudo comprobarla: ") + PamError.toString(e); root.refused() }
    }
    function submit() { if (typed === "" || pam.active) return; bad = false; note = ""; if (!pam.start()) { typed = ""; bad = true; note = Lang.t("PAM no está disponible"); refused() } }
    function type(t) { if (pam.active) return; bad = false; note = ""; awake = true; typed += t; rest.restart() }
    function erase(all) { typed = all ? "" : typed.slice(0, -1); bad = false; note = ""; rest.restart() }
    Timer { id: rest; interval: 20000; onTriggered: { root.typed = ""; root.awake = false; root.note = ""; root.bad = false } }
    readonly property bool caps: Hypr.devices.keyboards?.some(k => k.capsLock) ?? false
}
