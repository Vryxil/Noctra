import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.core
import qs.services
import qs.design

// Every way in from outside: Hyprland global shortcuts and `noctra` on the CLI.
Item {
    component Key: GlobalShortcut { appid: "noctra" }
    Repeater {
        model: Object.keys(Shell.modules)
        Item { required property string modelData; Key { name: modelData; description: "NOCTRA: " + Shell.modules[modelData].title; onPressed: Shell.toggle(modelData) } }
    }
    Key { name: "lock"; description: "NOCTRA: bloquear"; onPressed: Shell.lock() }
    Key { name: "volume-up"; onPressed: Audio.bump(1) }
    Key { name: "volume-down"; onPressed: Audio.bump(-1) }
    Key { name: "volume-mute"; onPressed: Audio.toggleMute() }
    Key { name: "mic-mute"; onPressed: Audio.toggleMic() }
    Key { name: "brightness-up"; onPressed: Light.bump(1) }
    Key { name: "brightness-down"; onPressed: Light.bump(-1) }
    Key { name: "media-play"; onPressed: Media.toggle() }
    Key { name: "media-next"; onPressed: Media.next() }
    Key { name: "media-prev"; onPressed: Media.prev() }

    IpcHandler {
        target: "noctra"
        function open(module: string): void { Shell.open(module) }
        function page(module: string, page: string): void { Shell.close(); Shell.open(module, { page: page }) }
        function toggle(module: string): void { Shell.toggle(module) }
        function close(): void { Shell.close() }
        function lock(): void { Shell.lock() }
        function volume(delta: int): void { Audio.bump(delta) }
        function mute(): void { Audio.toggleMute() }
        function mic(): void { Audio.toggleMic() }
        function brightness(delta: int): void { Light.bump(delta) }
        function media(action: string): void { action === "next" ? Media.next() : action === "prev" ? Media.prev() : Media.toggle() }
        function wallpaper(path: string): void { path === "next" ? Walls.shuffle(1) : path === "random" ? Walls.shuffle(0) : Walls.apply(path, "") }
        function profile(id: string): void { id === "next" ? Energy.cycle() : Energy.set(id) }
        function dnd(minutes: int): void { Notices.setDnd(minutes) }
        function status(): string {
            return JSON.stringify({ active: Shell.active, locked: Shell.locked, secure: Shell.secure, engine: Engine.online, volume: Audio.volume, muted: Audio.muted, brightness: Light.value,
                                    profile: Energy.active, profiles: Energy.profiles, wallpaper: Walls.current, palette: Theme.palette.tokens?.accent ?? "", notifications: Notices.history.length,
                                    dnd: Notices.dnd, player: Media.player?.identity ?? "", clips: Clips.items.length, walls: Walls.items.length })
        }
    }
}
