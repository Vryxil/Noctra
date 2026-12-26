pragma Singleton
import QtQuick
import Quickshell
import qs.core

// Upcoming events. khal is used when present; otherwise the shell says so.
Singleton {
    id: root
    property string source: ""
    property var events: []
    property bool asked: false
    property real _at: 0
    readonly property var days: { const s = {}; for (const e of events) s[e.key] = (s[e.key] ?? 0) + 1; return s }
    function refresh(force) {
        if (!force && Date.now() - _at < 300000) return
        _at = Date.now()
        Engine.call("calendar.agenda", { days: 45 }, r => {
            root.asked = true
            root.source = r.source
            root.events = r.events.map(e => {
                const p = String(e["start-date"]).split(/[-./]/).map(Number)
                const iso = p[0] > 31 ? [p[0], p[1], p[2]] : [p[2] < 100 ? 2000 + p[2] : p[2], p[1], p[0]]
                return { title: e.title, place: e.location ?? "", calendar: e.calendar ?? "", start: e["start-time"] ?? "", end: e["end-time"] ?? "", key: iso[0] + "-" + iso[1] + "-" + iso[2], when: new Date(iso[0], iso[1] - 1, iso[2]) }
            })
        })
    }
}
