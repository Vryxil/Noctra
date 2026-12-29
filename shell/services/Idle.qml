pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Idle timers, suspend handling and logind lock requests.
Singleton {
    id: root
    property bool awake: false            // "no dormir" switch in the dashboard
    IdleMonitor { enabled: Config.lock.afterMinutes > 0 && !root.awake; timeout: Config.lock.afterMinutes * 60; respectInhibitors: true; onIsIdleChanged: if (isIdle) Shell.lock() }
    IdleMonitor {
        enabled: Config.lock.screenOffMinutes > 0 && !root.awake && !Shell.locked
        timeout: Config.lock.screenOffMinutes * 60
        respectInhibitors: true
        // Locking switches this one off; that must not light a screen already resting.
        onIsIdleChanged: if (!Shell.locked) root.screens(!isIdle)
    }
    // Once locked there is no reason to keep the panel lit for long: it has its own time, and only that one counts.
    IdleMonitor { enabled: Shell.locked && Config.lock.lockedOffMinutes > 0 && !root.awake; timeout: Config.lock.lockedOffMinutes * 60; respectInhibitors: false; onIsIdleChanged: root.screens(!isIdle) }
    function screens(on) { Shell.hypr('hl.dispatch(hl.dsp.dpms({ action = "' + (on ? "on" : "off") + '" }))') }

    Connections {
        target: Engine
        function onEvent(name, data) {
            if (name === "session.lock") { if (data) Shell.lock(); else Shell.locked = false }
            else if (name === "session.sleep") {
                if (data && Config.lock.beforeSleep) { Shell.lock(); if (Shell.secure) Engine.call("session.ready") ; else grace.start() }
                else if (data) Engine.call("session.ready")
                else root.screens(true)
            }
        }
    }
    // The compositor confirms the lock covers every output: only then sleep.
    Connections { target: Shell; function onSecureChanged() { if (Shell.secure) { grace.stop(); Engine.call("session.ready") } } function onLockedChanged() { Engine.call("session.locked", { on: Shell.locked }); mark.setText(Shell.locked ? "1" : ""); root.keys() } }
    // Hyprland still runs, over a lock, the binds that ask for it, and its own config asks for volume, brightness
    // and media. A submap without binds (see init.lua) silences them all. Said at birth too: a shell that died may have left it on.
    function keys() {
        const name = '"noctra-bloqueo"'
        Hypr.run(Shell.locked ? 'hl.dispatch(hl.dsp.submap(' + name + '))' : 'if hl.get_current_submap() == ' + name + ' then hl.dispatch(hl.dsp.submap("reset")) end')
    }
    Component.onCompleted: if (Shell.onHyprland) keys()
    Timer { id: grace; interval: 3500; onTriggered: Engine.call("session.ready") }
    // If the shell dies while locked it must come back locked.
    FileView { id: mark; path: Paths.runtime + "/locked"; printErrors: false; blockLoading: true; onLoaded: if (text().trim() === "1") Shell.locked = true }

    function suspend() { Quickshell.execDetached(["systemctl", "suspend"]) }
    function reboot() { Quickshell.execDetached(["systemctl", "reboot"]) }
    function poweroff() { Quickshell.execDetached(["systemctl", "poweroff"]) }
    function logout() { Shell.onHyprland ? Shell.hypr("hl.dispatch(hl.dsp.exit())") : Quickshell.execDetached(["loginctl", "terminate-session", Quickshell.env("XDG_SESSION_ID") || ""]) }
}
