import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.core
import qs.services
import qs.design

// Every way in from outside: Hyprland global shortcuts and `noctra` on the CLI.
Item {
    id: root
    // While the session is locked every way in is shut, even if a bind reaches us.
    readonly property bool shut: Shell.locked
    component Key: GlobalShortcut { id: key; signal hit(); appid: "noctra"; onPressed: if (!Shell.locked) hit() }
    Repeater {
        model: Object.keys(Shell.modules)
        Item { required property string modelData; Key { name: modelData; description: "NOCTRA: " + Shell.modules[modelData].title; onHit: Shell.toggle(modelData) } }
    }
    Key { name: "session"; description: "NOCTRA: apagar, reiniciar o salir"; onHit: Shell.session() }
    Key { name: "lock"; description: "NOCTRA: bloquear"; onHit: Shell.lock() }
    Key { name: "shot"; description: "NOCTRA: elegir qué capturar"; onHit: Shots.choose("") }
    Key { name: "shot-area"; description: "NOCTRA: capturar un sector"; onHit: Shots.choose("sector") }
    Key { name: "shot-window"; description: "NOCTRA: capturar la ventana"; onHit: Shots.snap("ventana") }
    Key { name: "shot-screen"; description: "NOCTRA: capturar la pantalla"; onHit: Shots.snap("pantalla") }
    Key { name: "volume-up"; onHit: Audio.bump(1) }
    Key { name: "volume-down"; onHit: Audio.bump(-1) }
    Key { name: "volume-mute"; onHit: Audio.toggleMute() }
    Key { name: "mic-mute"; onHit: Audio.toggleMic() }
    Key { name: "brightness-up"; onHit: Light.bump(1) }
    Key { name: "brightness-down"; onHit: Light.bump(-1) }
    Key { name: "media-play"; onHit: Media.toggle() }
    Key { name: "media-next"; onHit: Media.next() }
    Key { name: "media-prev"; onHit: Media.prev() }

    IpcHandler {
        target: "noctra"
        function open(module: string): void { if (root.shut) return; Shell.open(module) }
        function page(module: string, page: string): void { if (root.shut) return; Shell.close(); Shell.open(module, { page: page }) }
        function session(): void { if (root.shut) return; Shell.session() }
        function toggle(module: string): void { if (root.shut) return; Shell.toggle(module) }
        function shot(what: string): void { if (root.shut) return; what === "ventana" || what === "pantalla" ? Shots.snap(what) : Shots.choose(what) }
        function close(): void { Shell.close() }
        function lock(): void { Shell.lock() }
        function volume(delta: int): void { if (root.shut) return; Audio.bump(delta) }
        function mute(): void { if (root.shut) return; Audio.toggleMute() }
        function mic(): void { if (root.shut) return; Audio.toggleMic() }
        function brightness(delta: int): void { if (root.shut) return; Light.bump(delta) }
        function media(action: string): void { if (root.shut) return; action === "next" ? Media.next() : action === "prev" ? Media.prev() : Media.toggle() }
        function wallpaper(path: string): void { if (root.shut) return; path === "next" ? Walls.shuffle(1) : path === "random" ? Walls.shuffle(0) : Walls.apply(path, "") }
        function profile(id: string): void { if (root.shut) return; id === "next" ? Energy.cycle() : Energy.set(id) }
        function dnd(minutes: int): void { if (root.shut) return; Notices.setDnd(minutes) }
        function status(): string {
            return JSON.stringify({ active: Shell.active, locked: Shell.locked, secure: Shell.secure, keeper: Shell.keeper, asked: Shell.asked, engine: Engine.online, volume: Audio.volume, muted: Audio.muted, brightness: Light.value,
                                    profile: Energy.active, profiles: Energy.profiles, wallpaper: Walls.current, palette: Theme.palette.tokens?.accent ?? "", notifications: Notices.history.length,
                                    dnd: Notices.dnd, player: Media.player?.identity ?? "", clips: Clips.items.length, walls: Walls.items.length })
        }
    }
}
