import QtQuick
import Quickshell
import qs.core
import qs.design
import qs.components
import qs.services

// "Rendimiento": one quantity at a time, said large, with its recent past
// behind it. The others wait in a line underneath, and choosing one moves
// the scene towards it.
FocusScope {
    id: p
    readonly property real presence: 0.42
    readonly property real cover: 0.97
    readonly property real k: Theme.k
    readonly property real mx: Math.max(56 * k, width * 0.055)
    readonly property var d: Perf.now
    readonly property var g: d.gpu.find(x => !x.asleep) ?? d.gpu[0] ?? null
    property string view: Shell.intent.page ?? "cpu"
    property string order: Config.perf.field === "mem" ? "mem" : "cpu"
    property int doomed: -1
    Component.onCompleted: { Perf.full++; _was = metrics.findIndex(x => x.id === view) }
    Component.onDestruction: Perf.full--
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    // Each layer enters from the side its card is on, the near ones faster.
    property int _was: -1
    property real turn: 1                 // 0 just changed .. 1 at rest
    property int side: 1
    onViewChanged: { const i = metrics.findIndex(x => x.id === view); if (_was >= 0 && i !== _was) { side = i > _was ? 1 : -1; turning.restart() } _was = i }
    NumberAnimation { id: turning; target: p; property: "turn"; from: 0; to: 1; duration: Motion.k * 620; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle }
    component Shift: Translate { property real reach: 0; x: (1 - p.turn) * p.side * reach * p.k }
    function step(n) { const i = metrics.findIndex(m => m.id === view); view = metrics[(i + n + metrics.length) % metrics.length].id }

    readonly property real ioMax: Math.max(1e6, ...Perf.rd, ...Perf.wr) * 1.1
    readonly property real netMax: Math.max(1e5, ...Perf.rx, ...Perf.tx) * 1.1
    readonly property var metrics: [
        { id: "cpu", name: Lang.t("Procesador"), v: Perf.cpu, max: 1, big: Math.round(d.cpu.load * 100) + "", unit: "%" },
        { id: "mem", name: Lang.t("Memoria"), v: Perf.mem, max: 1, big: Perf.gib(d.mem.used), unit: "GB" },
        ...(g ? [{ id: "gpu", name: Lang.t("Gráficos"), v: g.busy !== undefined ? Perf.gpu : [], max: 1, big: g.asleep ? Lang.t("Dormida") : g.busy !== undefined ? Math.round(g.busy * 100) + "" : "—", unit: g.busy !== undefined ? "%" : "" }] : []),
        { id: "io", name: Lang.t("Disco"), v: Perf.rd, o: Perf.wr, max: ioMax, big: Perf.bytes(d.io.read + d.io.write).split(" ")[0], unit: Perf.bytes(d.io.read + d.io.write, true).split(" ")[1] },
        { id: "net", name: Lang.t("Red"), v: Perf.rx, o: Perf.tx, max: netMax, big: Perf.bytes(d.net.rx + d.net.tx).split(" ")[0], unit: Perf.bytes(d.net.rx + d.net.tx, true).split(" ")[1] }
    ]
    readonly property var m: metrics.find(x => x.id === view) ?? metrics[0]
    readonly property string verdict: {
        if (!Perf.warm) return Lang.t("Midiendo")
        const c = d.cpu
        switch (m.id) {
        case "cpu": return (c.load < 0.15 ? Lang.t("En calma") : c.load < 0.5 ? Lang.t("Con holgura") : c.load < 0.85 ? Lang.t("Trabajando") : Lang.t("Al límite")) + (c.temp ? Lang.t(", a ") + Math.round(c.temp) + " °C" : "") + (c.freqMax ? Lang.t(" y ") + (c.freqMax / 1000).toFixed(1) + " GHz" : "")
        case "mem": return Lang.t("de ") + Perf.gib(d.mem.total) + " GB. " + Perf.gib(d.mem.cached ?? 0) + Lang.t(" en caché, disponibles al momento")
        case "gpu": return (g?.name ?? "") + (g?.asleep ? Lang.t(", apagada para ahorrar energía") : g?.temp ? Lang.t(", a ") + g.temp + " °C" : "")
        case "io": return Lang.t("Lee ") + Perf.bytes(d.io.read, true) + Lang.t(", escribe ") + Perf.bytes(d.io.write, true)
        default: return Lang.t("Baja ") + Perf.bytes(d.net.rx, true) + Lang.t(", sube ") + Perf.bytes(d.net.tx, true)
        }
    }

    // --- the past, behind the number --------------------------------------------------------
    Float {
        id: scene
        order: 0; depth: -0.2; travel: 40 * p.k
        x: p.mx + 330 * p.k; y: 36 * p.k; width: p.width - x; height: p.height * 0.47
        Trace {
            visible: p.m.v.length > 0; opacity: p.turn; transform: Shift { reach: 190 }
            anchors { fill: parent; leftMargin: 140 * p.k; rightMargin: p.mx; topMargin: 40 * p.k; bottomMargin: 8 * p.k }
            values: p.m.v; other: p.m.o ?? []; max: p.m.max; probe: true; weight: 2.5
            age: i => i === 0 ? Lang.t("ahora") : Lang.t("hace %1 s", Math.round(i * Config.perf.interval / 1000))
            show: (v, s) => p.view === "io" ? (s ? Lang.t("Escribe ") : Lang.t("Lee ")) + Perf.bytes(v, true) : p.view === "net" ? (s ? Lang.t("Sube ") : Lang.t("Baja ")) + Perf.bytes(v, true) : p.view === "mem" ? Perf.gib(v * p.d.mem.total) + " GB" : Math.round(v * 100) + Lang.t(" %")
        }
        Row {
            visible: p.m.o !== undefined; spacing: 22 * p.k; anchors { right: parent.right; rightMargin: p.mx; top: parent.top }
            Repeater { model: [{ c: Theme.accent, t: p.view === "io" ? Lang.t("Lectura") : Lang.t("Bajada") }, { c: Theme.inkSoft, t: p.view === "io" ? Lang.t("Escritura") : Lang.t("Subida") }]
                Row { required property var modelData; spacing: 8 * p.k; Rectangle { width: 18 * p.k; height: 3; radius: 2; color: modelData.c; anchors.verticalCenter: parent.verticalCenter } Txt { text: modelData.t; size: Type.caption; tone: 1 } } }
        }
    }
    Float {
        order: 1; depth: 0.5
        x: p.mx; y: 72 * p.k; width: 760 * p.k; height: 330 * p.k
        Txt { text: p.m.name; size: Type.title; tone: 1; opacity: p.turn; transform: Shift { reach: 44 } }
        Row {
            opacity: p.turn; transform: Shift { reach: 96 }
            y: 34 * p.k; spacing: 8 * p.k
            Txt { id: huge; text: p.m.big; size: text.length > 4 ? Type.display1 : Type.giant * 0.82; weight: 560; font.letterSpacing: -size * 0.045; renderType: Text.CurveRendering; topPadding: text.length > 4 ? 70 * p.k : 0 }
            Txt { text: p.m.unit; size: Type.head; tone: 1; anchors.baseline: huge.baseline }
        }
        Txt { y: 258 * p.k; text: p.verdict; size: Type.lead; tone: 1; width: parent.width; opacity: p.turn; transform: Shift { reach: 60 } }
    }

    // --- the other quantities ------------------------------------------------------------------
    Row {
        id: strip
        x: p.mx; y: p.height * 0.47 + 48 * p.k; spacing: 14 * p.k
        readonly property real w: (p.width - 2 * p.mx - (p.metrics.length - 1) * spacing) / p.metrics.length
        Repeater {
            model: p.metrics.length
            Float {
                id: mt
                required property int index
                readonly property var q: p.metrics[index]
                readonly property bool on: p.m.id === q.id
                order: 2 + index; depth: 0.35; width: strip.w; height: 124 * p.k
                Pane {
                    width: parent.width; height: parent.height; y: mt.on ? -8 * p.k : 0; Behavior on y { NumberAnimation { duration: Motion.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.settle } }
                    radius: Theme.r; density: mt.on ? 0.8 : 0.46; tint: mt.on ? Theme.mix(Theme.surface, Theme.accentDeep, 0.8) : Theme.surface; glow: mt.on ? 0.16 : 0.05; shade: 0.25
                    Trace { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 } height: 52 * p.k; values: mt.q.v; max: mt.q.max; weight: 1.5; color: mt.on ? Theme.accentSoft : Theme.inkMute; opacity: 0.75; layer.enabled: true
                        clip: true }
                    Txt { x: 20 * p.k; y: 16 * p.k; text: mt.q.name; size: Type.caption; tone: 1 }
                    Row { x: 20 * p.k; y: 36 * p.k; spacing: 5 * p.k; Txt { id: mv; text: mt.q.big; size: Type.title; weight: 600 } Txt { text: mt.q.unit; tone: 1; anchors.baseline: mv.baseline } }
                    Tap { anchors.fill: parent; onClicked: p.view = mt.q.id }
                }
            }
        }
    }

    // --- who is responsible ------------------------------------------------------------------------
    readonly property real low: strip.y + 124 * k + 34 * k
    Float {
        id: who
        order: 7; depth: 0.2; x: p.mx; y: p.low; width: strip.w * 3 + 2 * strip.spacing; height: p.height - y - 40 * p.k
        readonly property var list: [...p.d.procs].sort((a, b) => b[p.order] - a[p.order]).slice(0, Math.max(3, Math.floor((height - 52 * p.k) / (42 * p.k))))
        readonly property real peak: Math.max(p.order === "cpu" ? 0.05 : 1, ...list.map(x => x[p.order]))
        Txt { text: Lang.t("Quién lo usa"); size: Type.title }
        Tabs { anchors.right: parent.right; y: -6 * p.k; size: 38 * p.k; options: [{ id: "cpu", text: Lang.t("Procesador") }, { id: "mem", text: Lang.t("Memoria") }]; value: p.order; onPicked: v => { p.order = v; Config.perf.field = v } }
        Column {
            y: 48 * p.k; width: parent.width
            Repeater {
                model: who.list.length
                Item {
                    id: pr
                    required property int index
                    readonly property var q: who.list[index] ?? ({ name: "", cpu: 0, mem: 0, pid: 0 })
                    width: parent.width; height: 42 * p.k
                    // The bar is the row: length says how much, the words stay readable on it.
                    Rectangle { height: parent.height - 4 * p.k; radius: Theme.rSmall * 0.8; width: Math.max(radius * 2, parent.width * Math.min(1, pr.q[p.order] / who.peak)); color: Theme.alpha(Theme.accent, ph.hovered ? 0.24 : 0.13); Behavior on width { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } } }
                    Txt { x: 16 * p.k; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -2 * p.k; text: pr.q.name; weight: 540; width: parent.width - 420 * p.k }
                    Txt { visible: !ph.hovered || !pr.q.mine; anchors { right: vals.left; rightMargin: 26 * p.k; verticalCenter: vals.verticalCenter } text: pr.q.user ?? ""; size: Type.caption; tone: 2 }
                    Button { visible: ph.hovered && !!pr.q.mine; anchors { right: vals.left; rightMargin: 14 * p.k; verticalCenter: vals.verticalCenter } size: 32 * p.k; fontSize: Type.caption; kind: p.doomed === pr.q.pid ? "danger" : "soft"; text: p.doomed === pr.q.pid ? Lang.t("Pulsa otra vez") : Lang.t("Terminar")
                        onClicked: { if (p.doomed === pr.q.pid) { Engine.call("proc.signal", { pid: pr.q.pid, signal: 15 }); p.doomed = -1 } else { p.doomed = pr.q.pid; calm.restart() } } }
                    Row { id: vals; anchors { right: parent.right; rightMargin: 16 * p.k; verticalCenter: parent.verticalCenter; verticalCenterOffset: -2 * p.k } spacing: 10 * p.k
                        Txt { width: 76 * p.k; horizontalAlignment: Text.AlignRight; text: (pr.q.cpu * 100).toFixed(1) + Lang.t(" %"); tone: p.order === "cpu" ? 0 : 2 }
                        Txt { width: 90 * p.k; horizontalAlignment: Text.AlignRight; text: Perf.bytes(pr.q.mem); tone: p.order === "mem" ? 0 : 2 } }
                    HoverHandler { id: ph }
                }
            }
        }
        Timer { id: calm; interval: 3000; onTriggered: p.doomed = -1 }
    }

    // --- context for the chosen quantity --------------------------------------------------------------
    Float {
        id: ctx
        order: 8; depth: 0.2; x: who.x + who.width + 60 * p.k; y: p.low; width: p.width - x - p.mx; height: who.height
        component Fact: Column { property string t; property string v; visible: v !== ""; spacing: 0; width: (ctx.width - 24 * p.k) / 2
            Txt { text: parent.t; size: Type.caption; tone: 2 } Txt { text: parent.v; size: Type.lead; weight: 540; width: parent.width } }
        component Share: Column { property string t; property string v; property real f; spacing: 6 * p.k; width: ctx.width
            Item { width: parent.width; height: st.height; Txt { id: st; text: parent.parent.t; weight: 540; width: parent.width * 0.55 } Txt { anchors.right: parent.right; text: parent.parent.v; tone: 1 } }
            Rectangle { width: parent.width; height: 6 * p.k; radius: 3 * p.k; color: Theme.wash; Rectangle { height: parent.height; radius: parent.radius; width: Math.max(height, parent.width * parent.parent.f); color: parent.parent.f > 0.92 ? Theme.crit : Theme.accent; Behavior on width { NumberAnimation { duration: Motion.slow } } } } }
        Column {
            spacing: 18 * p.k; width: parent.width; opacity: p.turn; transform: Shift { reach: 70 }
            Txt { text: ({ cpu: Lang.t("Núcleo a núcleo"), mem: Lang.t("Reparto"), gpu: Lang.t("La gráfica"), io: Lang.t("Unidades"), net: Lang.t("Conexiones") })[p.view]; size: Type.title }
            Row {
                visible: p.view === "cpu"; spacing: Math.max(2, Math.min(8 * p.k, ctx.width / Math.max(1, p.d.cpu.cores.length) * 0.22)); height: 96 * p.k
                Repeater { model: p.view === "cpu" ? p.d.cpu.cores.length : 0
                    Item { id: co; required property int index; readonly property real v: p.d.cpu.cores[index] ?? 0
                        width: Math.min(64 * p.k, (ctx.width - (p.d.cpu.cores.length - 1) * parent.spacing) / p.d.cpu.cores.length); height: 96 * p.k
                        Rectangle { anchors.fill: parent; radius: Math.min(width / 3, 8 * p.k); color: Theme.wash }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; radius: Math.min(width / 3, 8 * p.k); height: Math.max(radius, parent.height * co.v); color: ch.hovered ? Theme.accentSoft : Theme.accent; opacity: 0.45 + 0.55 * co.v; Behavior on height { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } } }
                        HoverHandler { id: ch; onHoveredChanged: if (hovered) hint.i = co.index; else if (hint.i === co.index) hint.i = -1 } } }
            }
            Txt { id: hint; property int i: -1; visible: p.view === "cpu"; size: Type.caption; tone: 1
                text: i < 0 ? p.d.cpu.cores.length + Lang.t(" hilos. Señala uno para ver su dato.") : Lang.t("Hilo ") + (i + 1) + ": " + Math.round((p.d.cpu.cores[i] ?? 0) * 100) + Lang.t(" %") + (p.d.cpu.freq?.[i] ? Lang.t(" a ") + (p.d.cpu.freq[i] / 1000).toFixed(2) + " GHz" : "") }
            Share { visible: p.view === "mem"; t: Lang.t("En uso"); v: Perf.gib(p.d.mem.used) + " GB"; f: p.d.mem.used / p.d.mem.total }
            Share { visible: p.view === "mem"; t: Lang.t("Caché"); v: Perf.gib(p.d.mem.cached ?? 0) + " GB"; f: (p.d.mem.cached ?? 0) / p.d.mem.total }
            Share { visible: p.view === "mem" && p.d.mem.swapTotal > 0; t: Lang.t("Intercambio"); v: Perf.gib(p.d.mem.swapUsed) + Lang.t(" de ") + Perf.gib(p.d.mem.swapTotal) + " GB"; f: p.d.mem.swapUsed / Math.max(1, p.d.mem.swapTotal) }
            Txt { visible: p.view === "mem" && !p.d.mem.swapTotal; text: Lang.t("Sin intercambio configurado"); tone: 2 }
            Share { visible: p.view === "gpu" && !!p.g?.vramTotal; t: Lang.t("Memoria de vídeo"); v: Perf.gib(p.g?.vramUsed ?? 0) + Lang.t(" de ") + Perf.gib(p.g?.vramTotal ?? 1) + " GB"; f: (p.g?.vramUsed ?? 0) / (p.g?.vramTotal ?? 1) }
            Txt { visible: p.view === "gpu" && p.g?.busy === undefined && !p.g?.asleep; text: Lang.t("El controlador %1 no publica su uso.", p.g?.driver ?? ""); tone: 1; width: ctx.width; wrapMode: Text.WordWrap }
            Repeater { model: p.view === "io" ? p.d.disks.slice(0, 4) : []; Share { required property var modelData; t: modelData.mount === "/" ? Lang.t("Sistema") : modelData.mount; v: Perf.bytes(modelData.avail) + Lang.t(" libres"); f: modelData.used / Math.max(1, modelData.total) } }
            Flow { width: ctx.width; spacing: 16 * p.k
                Fact { t: Lang.t("Carga media"); v: p.view === "cpu" ? p.d.cpu.avg ?? "" : "" }
                Fact { t: p.d.cpu.tempLabel || Lang.t("Temperatura"); v: p.view === "cpu" && p.d.cpu.temp ? p.d.cpu.temp + " °C" : "" }
                Fact { t: "Kernel"; v: p.view === "cpu" ? Engine.machine.kernel ?? "" : "" }
                Fact { t: "Hyprland"; v: p.view === "cpu" ? Hypr.version : "" }
                Fact { t: Lang.t("Batería"); v: p.view === "cpu" && Energy.hasBattery ? Math.round(Energy.level * 100) + Lang.t(" %") + (Energy.watts > 0.1 ? ", " + Energy.watts.toFixed(1) + " W" : "") : "" }
                Fact { t: Lang.t("Encendido hace"); v: p.view === "cpu" && Perf.warm ? Perf.uptime(p.d.uptime) : "" }
                Fact { t: Lang.t("Frecuencia"); v: p.view === "gpu" && p.g?.freq ? p.g.freq + " MHz" : "" }
                Fact { t: Lang.t("Consumo"); v: p.view === "gpu" && p.g?.power ? p.g.power + " W" : "" }
                Fact { t: Lang.t("Controlador"); v: p.view === "gpu" ? p.g?.driver ?? "" : "" }
                Repeater { model: p.view === "net" ? p.d.net.links.slice(0, 4) : []; Fact { required property var modelData; t: modelData.name; v: "↓ " + Perf.bytes(modelData.rxTotal) + "   ↑ " + Perf.bytes(modelData.txTotal) } }
            }
        }
    }
}
