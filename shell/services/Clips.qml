pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.core

// Clipboard history. Storage and filtering happen in noctrad.
Singleton {
    id: root
    property var items: []
    property bool available: false
    property var skipped: null            // last entry refused, for the panel's notice
    readonly property var pinned: items.filter(i => i.pinned)

    function configure() {
        const c = Config.clipboard
        Engine.call("clipboard.configure", { enabled: c.enabled, images: c.images, persist: c.persist, guard: c.guard, limit: c.limit, ttlHours: c.ttlHours, exclude: [...c.exclude] })
    }
    function copy(id) { Engine.call("clipboard.copy", { id: id }) }
    function text(t) { Engine.call("clipboard.text", { text: t }) }
    function pin(id, on) { Engine.call("clipboard.pin", { id: id, on: on }) }
    function remove(id) { Engine.call("clipboard.remove", { id: id }) }
    function clear(all) { Engine.call("clipboard.clear", { keepPinned: !all }) }

    readonly property string focus: (Shell.onHyprland ? Hyprland.activeToplevel?.wayland?.appId : ToplevelManager.activeToplevel?.appId) ?? ""
    onFocusChanged: if (Engine.online) Engine.call("clipboard.focus", { app: focus })
    Connections {
        target: Engine
        function onOnlineChanged() { if (Engine.online) { root.configure(); Engine.call("clipboard.focus", { app: root.focus }) } }
        function onEvent(name, data) {
            if (name === "clipboard") { root.items = data.items; root.available = data.available }
            else if (name === "clipboard.skipped") root.skipped = Object.assign({ at: Date.now() }, data)
        }
    }
    Connections {
        target: Config.clipboard
        function onEnabledChanged() { root.configure() } function onImagesChanged() { root.configure() } function onPersistChanged() { root.configure() }
        function onGuardChanged() { root.configure() } function onLimitChanged() { root.configure() } function onTtlHoursChanged() { root.configure() } function onExcludeChanged() { root.configure() }
    }
}
