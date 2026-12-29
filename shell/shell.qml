//@ pragma UseQApplication
//@ pragma ShellId noctra
import QtQuick
import Quickshell
import qs.core
import qs.services
import qs.surfaces
import qs.lock

ShellRoot {
    // Services with side effects of their own start here, once.
    readonly property var keep: [Walls, Notices, Idle, Clips, Light, Energy, Hypr, Media, Audio, Net, Blue, Dns, Shots, Live, Pointer]
    // An update replaces a hundred files: restart once, do not reload a hundred times.
    Component.onCompleted: Quickshell.watchFiles = Quickshell.env("NOCTRA_DEV") === "1"
    readonly property bool newcomer: Config.fresh && Lang.en
    onNewcomerChanged: if (newcomer) Shots.english()
    Variants { model: Quickshell.screens; Backdrop {} }
    Variants { model: Quickshell.screens; Bar {} }
    Stage {}
    Toasts {}
    Osd {}
    Lock {}
    Commands {}
    Files {}
    Share {}
    // Apart, and by name: with a Quickshell that lacks polkit only this is missed, not the desktop.
    LazyLoader { active: Config.ready && Config.lock.agent; source: Quickshell.shellPath("surfaces/Auth.qml") }
    Variants { model: Quickshell.screens; Capture {} }
}
