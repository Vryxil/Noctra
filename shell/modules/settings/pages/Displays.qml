import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services
import qs.modules.settings

Page {
    id: p
    property var caps: []
    property string sel: ""
    property var draft: ({})               // unsaved changes per monitor
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var mon: Hypr.monitors.find(m => m.name === sel) ?? Hypr.monitors[0] ?? null
    readonly property var cap: caps.find(c => mon && c.name === mon.name) ?? null
    readonly property var cfg: mon ? Object.assign(Hypr.describe(mon), Config.displays.monitors[mon.name] ?? {}, Hypr.trial?.next[mon.name] ?? {}, draft[mon.name] ?? {}) : null
    readonly property var ddc: Light.displays.find(d => mon && d.connector === mon.name) ?? null
    Component.onCompleted: { Hypr.refresh(); Engine.call("display.caps", {}, c => p.caps = c); if (!Light.displays.length) Light.detect() }

    function set(o) { const d = Object.assign({}, draft); d[mon.name] = Object.assign({}, cfg, o); draft = d }
    function size(m) { return String(m ?? "").split("@")[0] }
    // Monitors announce the same rate several times: other timings, or 59.94 next to 60.
    // One entry each, the one closest to the round number.
    readonly property var modes: {
        const o = {}, off = r => Math.abs(r - Math.round(r))
        for (const m of mon?.availableModes ?? []) {
            const [s, r] = m.replace("Hz", "").split("@"), l = o[s] = o[s] ?? [], i = l.findIndex(x => Math.round(x) === Math.round(r))
            if (i < 0) l.push(r); else if (off(r) < off(l[i])) l[i] = r
        }
        for (const s in o) o[s].sort((a, b) => b - a)
        return o
    }
    // A new resolution keeps the refresh rate when it can, and never drops below the best one under it.
    function rate(s) { const now = parseFloat(String(cfg?.mode).split("@")[1]) || 60; return modes[s].find(r => parseFloat(r) <= now + 0.5) ?? modes[s][modes[s].length - 1] }
    readonly property var scales: {
        if (!cfg) return []
        const [w, h] = size(cfg.mode).split("x").map(Number)
        // Hyprland only accepts scales that divide the mode into whole logical pixels.
        return [1, 1.2, 1.25, 1.333333, 1.5, 1.6, 1.666667, 1.875, 2, 2.4, 2.5, 3].filter(s => { const a = w / s, b = h / s; return Math.abs(a - Math.round(a)) < 0.01 && Math.abs(b - Math.round(b)) < 0.01 && a >= 960 })
    }

    Group {
        visible: !Hypr.on
        Line { title: Lang.t("Hyprland no está en marcha"); hint: Lang.t("La resolución, la escala y la disposición se gestionan desde Hyprland. El brillo y el color por DDC/CI siguen disponibles.") }
    }

    // --- arrangement: drag to place -----------------------------------------------------
    Pane {
        id: map
        visible: Hypr.monitors.length > 0
        width: parent.width; height: 300 * Theme.k; radius: Theme.rLarge; density: 0.5; glow: 0.16
        readonly property var boxes: Hypr.monitors.filter(m => !m.disabled).map(m => {
            const c = Object.assign(Hypr.describe(m), Config.displays.monitors[m.name] ?? {}, Hypr.trial?.next[m.name] ?? {}, p.draft[m.name] ?? {}), r = c.transform % 2 === 1
            const [w, h] = p.size(c.mode).split("x").map(Number), [x, y] = c.position.split("x").map(Number)
            return { name: m.name, x: x, y: y, w: (r ? h : w) / c.scale, h: (r ? w : h) / c.scale, label: p.caps.find(k => k.name === m.name)?.model || m.model || m.name }
        })
        readonly property real x0: Math.min(...boxes.map(b => b.x)); readonly property real y0: Math.min(...boxes.map(b => b.y))
        readonly property real x1: Math.max(...boxes.map(b => b.x + b.w)); readonly property real y1: Math.max(...boxes.map(b => b.y + b.h))
        readonly property real f: Math.min((width - 120 * Theme.k) / Math.max(1, x1 - x0), (height - 80 * Theme.k) / Math.max(1, y1 - y0))
        Repeater {
            model: map.boxes
            Item {
                id: bx
                required property var modelData
                readonly property bool on: p.mon?.name === modelData.name
                x: (map.width - (map.x1 - map.x0) * map.f) / 2 + (modelData.x - map.x0) * map.f + 3; y: (map.height - (map.y1 - map.y0) * map.f) / 2 + (modelData.y - map.y0) * map.f + 3
                width: modelData.w * map.f - 6; height: modelData.h * map.f - 6
                Photo { anchors.fill: parent; radius: Theme.rSmall; source: Paths.url(Walls.items.find(i => i.path === Walls.pathFor(bx.modelData.name))?.thumb || Walls.pathFor(bx.modelData.name)); decode: 480; dim: bx.on ? 0.15 : 0.6; Behavior on dim { NumberAnimation { duration: Motion.base } } }
                Column { anchors.centerIn: parent; width: parent.width - 20
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: bx.modelData.label; size: Type.lead; weight: 600 }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: bx.modelData.name; size: Type.caption; tone: 1 } }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
                    property point g; property bool moved: false
                    onPressed: e => { g = Qt.point(e.x, e.y); moved = false; p.sel = bx.modelData.name }
                    onPositionChanged: e => { if (map.boxes.length > 1 && (moved || Math.abs(e.x - g.x) + Math.abs(e.y - g.y) > 8)) { moved = true; bx.x += e.x - g.x; bx.y += e.y - g.y } }
                    onReleased: if (moved) map.drop(bx.modelData, bx.x, bx.y)
                }
            }
        }
        // Lets go next to the nearest neighbour: monitors must touch and never overlap.
        function drop(b, px, py) {
            const x = x0 + (px - 3 - (width - (x1 - x0) * f) / 2) / f, y = y0 + (py - 3 - (height - (y1 - y0) * f) / 2) / f
            let best = null
            for (const o of boxes) if (o.name !== b.name) for (const c of [
                { x: o.x + o.w, y: Math.max(o.y - b.h + 100, Math.min(o.y + o.h - 100, y)) }, { x: o.x - b.w, y: Math.max(o.y - b.h + 100, Math.min(o.y + o.h - 100, y)) },
                { x: Math.max(o.x - b.w + 100, Math.min(o.x + o.w - 100, x)), y: o.y + o.h }, { x: Math.max(o.x - b.w + 100, Math.min(o.x + o.w - 100, x)), y: o.y - b.h }]) {
                if (Math.abs(c.y - o.y) < 60) c.y = o.y
                if (Math.abs(c.x - o.x) < 60) c.x = o.x
                if (boxes.some(q => q.name !== b.name && c.x < q.x + q.w - 1 && c.x + b.w > q.x + 1 && c.y < q.y + q.h - 1 && c.y + b.h > q.y + 1)) continue
                const d = Math.hypot(c.x - x, c.y - y)
                if (!best || d < best.d) best = { x: c.x, y: c.y, d: d }
            }
            if (best) p.set({ position: Math.round(best.x) + "x" + Math.round(best.y) }); else p.draft = Object.assign({}, p.draft)
        }
    }

    // --- pending changes -------------------------------------------------------------------
    Pane {
        visible: p.dirty || Hypr.trial !== null || Hypr.failure !== ""
        width: parent.width; height: 76 * Theme.k; radius: height / 2; tint: Theme.mix(Theme.surface, Theme.accentDeep, 0.8); density: 0.85
        Txt { x: 34 * Theme.k; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 400 * Theme.k; weight: 540; size: Type.lead
            text: Hypr.trial ? Lang.t("¿Se ve bien?  ") + Hypr.trial.seconds + " s" : p.dirty ? Lang.t("Cambios sin aplicar") : Lang.t("Hyprland no aceptó el cambio") }
        Row {
            anchors { right: parent.right; rightMargin: 16 * Theme.k; verticalCenter: parent.verticalCenter } spacing: 10 * Theme.k
            Button { text: Hypr.trial ? Lang.t("Volver") : Lang.t("Descartar"); kind: "plain"; onClicked: { if (Hypr.trial) Hypr.revertMonitors(); p.draft = ({}); Hypr.failure = "" } }
            Button { visible: Hypr.trial !== null || p.dirty; text: Hypr.trial ? Lang.t("Conservar") : Lang.t("Probar"); kind: "solid"; onClicked: { if (Hypr.trial) Hypr.keepMonitors(); else { Hypr.tryMonitors(p.draft); p.draft = ({}) } } }
        }
    }

    Group {
        visible: p.mon !== null && p.cfg !== null
        title: p.cap?.model || p.mon?.model || p.mon?.name || ""
        Select { title: Lang.t("Resolución"); value: p.cfg ? p.size(p.cfg.mode) : ""; options: Object.keys(p.modes).map(s => ({ id: s, text: s.replace("x", " × "), note: s === Object.keys(p.modes)[0] ? "nativa" : "" }))
            onPicked: s => p.set({ mode: s + "@" + p.rate(s), scale: 1 }) }
        Select { title: Lang.t("Frecuencia"); value: { const r = parseFloat(String(p.cfg?.mode).split("@")[1]); return (p.modes[p.size(p.cfg?.mode)] ?? []).find(x => Math.round(x) === Math.round(r)) ?? "" }
            options: (p.modes[p.size(p.cfg?.mode)] ?? []).map(r => ({ id: r, text: Math.round(r) + " Hz" })); onPicked: r => p.set({ mode: p.size(p.cfg.mode) + "@" + r }) }
        Line { title: Lang.t("Escala"); hint: Lang.t("Solo las que dan píxeles enteros en esta resolución")
            below: Tabs { options: p.scales.map(s => ({ id: s, text: Math.round(s * 100) + Lang.t(" %") })); value: p.scales.find(s => Math.abs(s - (p.cfg?.scale ?? 1)) < 0.01); onPicked: s => p.set({ scale: s }) } }
        Line { title: Lang.t("Orientación"); Tabs { options: [{ id: 0, text: Lang.t("Horizontal") }, { id: 1, text: "90°" }, { id: 2, text: "180°" }, { id: 3, text: "270°" }]; value: p.cfg?.transform ?? 0; onPicked: v => p.set({ transform: v }) } }
        Line { visible: p.cap?.vrr ?? false; title: Lang.t("Frecuencia variable")
            hint: { const hz = Math.round(parseFloat(String(p.cfg?.mode).split("@")[1])) + " Hz", low = p.cap?.vmin ? p.cap.vmin + " Hz" : ""
                return [Lang.t("Fija a %1, se mueva algo o no", hz), low ? Lang.t("Sigue a la imagen: baja a %1 si nada se mueve y sube al usarlo", low) : Lang.t("Sigue a la imagen: baja si nada se mueve y sube al usarlo"), Lang.t("Fija a %1 en el escritorio; a pantalla completa sigue al juego o al vídeo", hz)][p.cfg?.vrr ?? 0] ?? "" }
            Tabs { options: [{ id: 0, text: "No" }, { id: 1, text: Lang.t("Siempre") }, { id: 2, text: Lang.t("A pantalla completa") }]; value: p.cfg?.vrr ?? 0; onPicked: v => p.set({ vrr: v }) } }
        Line { visible: (p.cap?.bits ?? 0) >= 10; title: Lang.t("Profundidad de color"); hint: Lang.t("El panel declara hasta ") + (p.cap?.bits ?? 8) + Lang.t(" bits por canal")
            Tabs { options: [{ id: 8, text: "8 bits" }, { id: 10, text: "10 bits" }]; value: p.cfg?.bitdepth ?? 8; onPicked: v => p.set({ bitdepth: v }) } }
        Line { visible: p.cap?.hdr ?? false; title: Lang.t("Alto rango dinámico"); hint: Lang.t("Usa 10 bits y el espacio de color HDR de Hyprland")
            Switch { checked: p.cfg?.cm === "hdr"; onToggled: v => p.set(v ? { cm: "hdr", bitdepth: 10 } : { cm: "srgb" }) } }
        Line { visible: Hypr.monitors.length > 1; title: Lang.t("Usar esta pantalla"); Switch { checked: !(p.cfg?.disabled ?? false); enabled: checked ? Hypr.monitors.filter(m => !m.disabled).length > 1 : true; onToggled: v => p.set({ disabled: !v }) } }
    }

    // --- light and colour from the monitor itself --------------------------------------------
    Group {
        id: panel
        title: Lang.t("Luz y color del monitor")
        readonly property var names: ({ brillo: Lang.t("Brillo"), contraste: Lang.t("Contraste"), rojo: Lang.t("Rojo"), verde: Lang.t("Verde"), azul: Lang.t("Azul"), nitidez: Lang.t("Nitidez"), volumen: Lang.t("Volumen del monitor"), preset: Lang.t("Temperatura del panel") })
        readonly property var d: p.ddc ?? (Hypr.on ? null : Light.main)
        note: d ? (d.kind === "backlight" ? Lang.t("Retroiluminación integrada. Los paneles internos no ofrecen ajustes RGB.") : Lang.t("Ajustes guardados en el propio monitor por DDC/CI. Solo aparecen los que declara.")) : ""
        Line { visible: !panel.d; title: Lang.t("Sin control directo"); hint: Light.ddc && Light.ddc !== "ok" ? "DDC/CI: " + Lang.said(Light.ddc) : Lang.t("Este monitor no responde a DDC/CI."); Button { text: Lang.t("Volver a buscar"); onClicked: Light.detect() } }
        Repeater {
            model: panel.d?.features.filter(f => panel.names[f.key]).map(f => f.key) ?? []
            Loader {
                id: fl
                required property string modelData
                readonly property var f: Light.feature(panel.d, modelData)
                width: parent.width
                sourceComponent: f?.choice ? pick : slide
                Component { id: slide; Range { title: panel.names[fl.modelData]; value: fl.f?.ratio ?? 0; show: v => Math.round(v * (fl.f?.max ?? 100)) + ""; onMoved: v => Light.set(panel.d, fl.modelData, v) } }
                Component { id: pick; Select { title: panel.names[fl.modelData]; value: fl.f?.value; options: (fl.f?.options ?? []).map(o => ({ id: o.value, text: o.label })); onPicked: v => Light.set(panel.d, fl.modelData, v) } }
            }
        }
    }
    Group {
        title: Lang.t("Filtro nocturno")
        note: Light.nightReady ? "" : Lang.t("Requiere hyprsunset, que no está instalado.")
        Line { title: Lang.t("Tono cálido"); hint: Lang.t("Reduce el azul de todas las pantallas"); on: Light.nightReady; Switch { checked: Config.light.night; onToggled: v => Config.light.night = v } }
        Range { title: Lang.t("Temperatura"); on: Light.nightReady && Config.light.night; value: Config.light.kelvin; from: 2200; to: 6500; show: v => Math.round(v / 100) * 100 + " K"; onMoved: v => Config.light.kelvin = Math.round(v / 50) * 50 }
        Range { title: Lang.t("Intensidad"); on: Light.nightReady && Config.light.night; value: Config.light.gamma; from: 50; to: 100; show: v => Math.round(v) + Lang.t(" %"); onMoved: v => Config.light.gamma = Math.round(v) }
    }

    aside: [
        Pane {
            visible: p.mon !== null
            width: parent.width; height: fact.height + 48 * Theme.k; density: 0.45; shade: 0.2
            Column {
                id: fact; x: 24 * Theme.k; y: 24 * Theme.k; width: parent.width - 48 * Theme.k; spacing: 16 * Theme.k
                component Fact: Column { property string t; property string v; visible: v !== ""; width: parent.width; spacing: 1
                    Txt { text: parent.t; size: Type.caption; tone: 2 } Txt { text: parent.v; width: parent.width; wrapMode: Text.WordWrap } }
                Txt { text: Lang.t("Qué admite"); size: Type.lead; weight: 580 }
                Fact { t: Lang.t("Modos disponibles"); v: { const n = Object.values(p.modes).reduce((t, l) => t + l.length, 0); return n ? n + "" : "" } }
                Fact { t: Lang.t("Tamaño físico"); v: p.cap?.wcm ? Math.round(Math.hypot(p.cap.wcm, p.cap.hcm) / 2.54 * 10) / 10 + "″, " + p.cap.wcm + " × " + p.cap.hcm + " cm" : "" }
                Fact { t: Lang.t("Color por canal"); v: p.cap?.bits ? p.cap.bits + " bits" : "" }
                Fact { t: Lang.t("Frecuencia variable"); v: p.cap ? (p.cap.vrr ? (p.cap.vmax ? p.cap.vmin + "–" + p.cap.vmax + " Hz" : Lang.t("Sí")) : Lang.t("No la declara")) : "" }
                Fact { t: "HDR"; v: p.cap ? (p.cap.hdr ? Lang.t("Sí") : Lang.t("No lo declara")) : "" }
                Fact { t: Lang.t("Control DDC/CI"); v: p.ddc?.kind === "ddc" ? Lang.t("Disponible") : p.ddc ? Lang.t("Panel interno") : Lang.said(Light.ddc) }
                Fact { t: Lang.t("Fabricación"); v: p.cap?.year ? p.cap.year + "" : "" }
                Txt { visible: !p.cap; text: Lang.t("Este conector no publica su EDID, así que solo se ofrece lo que Hyprland confirma."); size: Type.caption; tone: 2; width: parent.width; wrapMode: Text.WordWrap }
            }
        }
    ]
}
