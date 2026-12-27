pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core

// Battery (UPower) and power profiles (power-profiles-daemon via noctrad).
Singleton {
    id: root
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!battery?.ready && battery.isPresent && battery.isLaptopBattery
    readonly property real level: hasBattery ? battery.percentage : 0
    readonly property bool charging: hasBattery && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool full: hasBattery && battery.state === UPowerDeviceState.FullyCharged
    readonly property bool plugged: !UPower.onBattery
    readonly property real watts: hasBattery ? Math.abs(battery.changeRate) : 0
    readonly property real health: hasBattery && battery.healthSupported ? battery.healthPercentage : -1
    readonly property var peripherals: UPower.devices.values.filter(d => d.ready && !d.isLaptopBattery && d.type !== UPowerDeviceType.LinePower && d.type !== UPowerDeviceType.Battery && d.percentage > 0)

    property var profile: ({ available: false, reason: "consultando" })
    property string failure: ""
    readonly property bool supported: profile.available === true
    readonly property string active: profile.active ?? ""
    readonly property var profiles: (profile.profiles ?? []).map(p => p.id)
    signal profileTouched(string id)

    readonly property var info: ({
        "power-saver": { name: Lang.t("Ahorro"), glyph: "leaf", hint: Lang.t("Frecuencias contenidas y mínimo consumo") },
        "balanced": { name: Lang.t("Equilibrado"), glyph: "balance", hint: Lang.t("El sistema decide según la carga") },
        "performance": { name: Lang.t("Rendimiento"), glyph: "rocket", hint: Lang.t("Frecuencias sostenidas, más calor y consumo") }
    })
    function time(s) { if (!s || s <= 0) return ""; const h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60); return h ? h + " h " + String(m).padStart(2, "0") + " min" : m + " min" }
    readonly property string remaining: !hasBattery ? "" : full ? Lang.t("Carga completa") : charging ? (battery.timeToFull > 0 ? time(battery.timeToFull) + Lang.t(" para completar") : Lang.t("Cargando")) : battery.timeToEmpty > 0 ? time(battery.timeToEmpty) + Lang.t(" restantes") : Lang.t("En batería")
    function set(id) { failure = ""; Engine.call("power.set", { profile: id }, () => {}, e => root.failure = e) }
    function cycle() { const i = profiles.indexOf(active); if (profiles.length) set(profiles[(i + 1) % profiles.length]) }

    Connections {
        target: Engine
        function onEvent(name, data) {
            if (name !== "power") return
            const before = root.active
            root.profile = data
            if (before && data.active && before !== data.active) root.profileTouched(data.active)
        }
    }
    // One warning per threshold and discharge cycle.
    property int _warned: 100
    onLevelChanged: _check()
    onChargingChanged: if (charging) _warned = 100
    function _check() {
        if (!hasBattery || charging || plugged) return
        const pct = level * 100
        for (const t of [5, 10, 20]) if (pct <= t && _warned > t) {
            _warned = t
            Notices.post({ summary: t <= 5 ? Lang.t("Batería crítica") : Lang.t("Batería baja"), body: Math.round(pct) + " % · " + remaining, glyph: "battery", urgency: t <= 10 ? 2 : 1, category: "sistema", app: "NOCTRA" })
            break
        }
    }
}
