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
    readonly property var keep: [Walls, Notices, Idle, Clips, Light, Energy, Hypr, Media, Audio, Net, Blue]
    Variants { model: Quickshell.screens; Backdrop {} }
    Variants { model: Quickshell.screens; Bar {} }
    Stage {}
    Toasts {}
    Osd {}
    Lock {}
    Commands {}
    Picker {}
}
