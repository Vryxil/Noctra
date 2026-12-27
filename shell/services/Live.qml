pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design

// Animated wallpapers from Wallpaper Engine. waywallen draws them; it is
// downloaded, configured, updated and deleted from here (installer/live.py).
// Under each one NOCTRA keeps a still picture, which gives the palette, the lock
// screen and what is seen while nothing moves.
Singleton {
    id: root
    readonly property var c: Config.live
    readonly property string folder: Quickshell.env("NOCTRA_LIVE") || (Quickshell.env("XDG_DATA_HOME") || Paths.home + "/.local/share") + "/noctra/live"
    readonly property var tool: ["python3", "-B", Paths.root + "/installer/live.py"]

    property bool known: false             // the state below has been read
    property bool installed: false
    property string app: ""
    property string plugin: ""
    property string latestApp: ""
    property string latestPlugin: ""
    property bool newer: false
    property real size: 0
    property real checked: 0               // seconds, as the disk knows it
    property string busy: ""               // install | update | remove | check
    property string step: ""
    property real part: 0
    property string trouble: ""
    readonly property bool ready: c.on && installed && busy !== "remove"

    // --- what is on the screens -------------------------------------------------------
    property string stage: ""              // "" | starting | playing | failed
    property string fault: ""
    readonly property bool wanted: ready && !_swap && Quickshell.screens.some(s => of(s.name))
    function of(screen) { const s = c.set[screen]; return (s === undefined ? c.set[""] : s) || null }
    function covers(screen) { return stage === "playing" && wanted && !!of(screen) }
    readonly property bool rest: Shell.locked || (c.battery && Energy.hasBattery && !Energy.plugged)
    property bool _swap: false             // its files are being replaced

    function use(item, screen) {
        if (!item || !ready || _making) return
        _making = true; fault = ""
        const to = folder + "/fijas/" + Qt.md5(item.dir + item.path) + ".jpg"
        const done = ok => {
            _making = false
            if (!ok) { fault = Lang.t("No se pudo leer su imagen"); return }
            const now = Walls.pathFor(screen || Quickshell.screens[0]?.name)
            if (!now.startsWith(folder)) c.before = now
            const s = screen ? Object.assign({}, c.set) : {}
            s[screen || ""] = { dir: item.dir, name: item.name, kind: item.kind }
            _mine = true; Walls.apply(to, screen); _mine = false
            c.set = s
            _show()
        }
        const soft = () => Engine.call("theme.still", { from: item.path, to: to }, () => done(true), () => done(false))
        if (item.kind === "video" && item.file) { frame.then = ok => ok ? done(true) : soft(); frame.command = [...tool, "frame", item.file, to]; frame.running = true }
        else soft()
    }
    property bool _making: false
    property bool _mine: false
    // Any other wallpaper takes the place of an animated one.
    function left(screen) {
        if (_mine || !Object.keys(c.set).length) return
        if (!screen) { c.set = {}; return }
        const s = Object.assign({}, c.set)
        s[screen] = false
        c.set = Object.values(s).some(x => x) ? s : {}
    }
    function shuffle(d) {
        if (!items.length) return
        const i = items.findIndex(x => x.dir === c.set[""]?.dir)
        let n = d ? (i + d + items.length) % items.length : Math.floor(Math.random() * items.length)
        if (n === i && items.length > 1) n = (n + 1) % items.length
        use(items[n], "")
    }
    function _still() {                     // the last ordinary wallpaper comes back
        c.set = {}
        const all = Object.assign({}, Config.wallpaper.perMonitor), mine = p => p && p.startsWith(folder)
        for (const k in all) if (mine(all[k].path)) Walls.patch(k, { path: null })
        if (mine(Config.wallpaper.current)) Walls.apply(c.before && !mine(c.before) ? c.before : Paths.wallpapers + "/penumbra.jpg", "")
    }

    onWantedChanged: _run()
    function _run() {
        if (wanted) { gone.stop(); if (player.running) _show(); else { stage = "starting"; player.running = true } }
        // The still picture is already back on top; then it can go.
        else { stage = ""; Motion.still ? player.running = false : gone.restart() }
    }
    Timer { id: gone; interval: 700; onTriggered: player.running = false }
    readonly property string _how: JSON.stringify({ sound: c.sound, fps: c.fps, fit: Config.wallpaper.fit, still: Motion.still, library: c.library })
    on_HowChanged: if (player.running) again.restart()
    Timer { id: again; interval: 900; onTriggered: if (player.running) { root._restart = true; root.stage = "starting"; player.running = false } }
    property bool _restart: false
    property int _falls: 0
    Process {
        id: player
        command: [...root.tool, "run", root._how]
        stdout: StdioCollector { id: words }
        onStarted: { root._paused = false; root._show() }
        onExited: c => {
            const asked = root._restart || !root.wanted
            root._restart = false
            if (!root.wanted || root.stage === "failed") return      // retry() brings it back
            if (asked) { player.running = true; return }
            let why = ""
            try { why = JSON.parse(words.text.trim().split("\n").pop()).trouble ?? "" } catch (e) {}
            if (!why && ++root._falls < 3) { root.stage = "starting"; back.restart(); return }
            root._fail(why || Lang.t("waywallen se cerró solo"))
        }
    }
    Timer { id: back; interval: 2500; onTriggered: if (root.wanted) player.running = true }
    Timer { interval: 600000; running: player.running && root._falls > 0; onTriggered: root._falls = 0 }

    function _show() { if (!wanted) return; if (player.running) put.restart(); else if (stage === "failed") retry() }
    Timer { id: put; interval: 60; onTriggered: {
        if (show.running) { show.stale = true; return }
        const s = {}
        for (const x of Quickshell.screens) { const w = root.of(x.name); if (w) s[x.name] = w.dir }
        if (!Object.keys(s).length || !player.running) return
        show.stale = false
        show.command = [...root.tool, "show", JSON.stringify({ screens: s, library: root.c.library })]
        show.running = true
    } }
    Process { id: show; property bool stale
        stdout: StdioCollector { onStreamFinished: {
            let r = {}
            try { r = JSON.parse(text.trim().split("\n").pop()) } catch (e) {}
            if (show.stale || root._restart) { put.restart(); return }
            if (!root.wanted || !player.running) return
            if (r.ok) { root.stage = "playing"; root.fault = ""; root._pause() }
            else root._fail(r.trouble || Lang.t("waywallen no respondió"))
        } } }
    function _fail(why) {
        console.warn("fondos animados:", why)
        const gpu = /drm|vulkan|vk_|VK_|gpu|render.?node|pool_create|dmabuf/i.test(why), n = Object.values(c.set).find(x => x)?.name ?? ""
        fault = gpu ? Lang.t("La tarjeta gráfica o su controlador no puede dibujarlo") : why.length > 90 || /[_=;]/.test(why) ? Lang.t("waywallen no pudo mostrarlo") : Lang.said(why)
        stage = "failed"
        Notices.post({ summary: n ? Lang.t("«") + n + Lang.t("» se queda quieto") : Lang.t("El fondo no se mueve"), body: fault + ".", glyph: "image", transient: true })
        player.running = false
    }
    function retry() { if (stage !== "failed") return; stage = "starting"; fault = ""; _falls = 0; player.running ? _show() : player.running = true }
    Connections { target: Quickshell; function onScreensChanged() { root._show() } }

    property bool _paused: false
    onRestChanged: _pause()
    function _pause() { if (stage === "playing" && rest !== _paused) { _paused = rest; Quickshell.execDetached([...tool, "pause", rest ? "1" : "0"]) } }

    // --- the user's wallpapers ----------------------------------------------------------
    property var items: []
    property string steam: ""              // bien | no: no Steam | sin: no Wallpaper Engine | vacio: nothing subscribed
    property int other: 0
    property bool looking: false
    function look() { if (ready && !scan.running) { looking = true; scan.running = true } }
    onReadyChanged: { if (ready) look(); else items = [] }
    Process { id: scan; command: [...root.tool, "scan", root.c.library]
        stdout: StdioCollector { onStreamFinished: { root.looking = false; try { const r = JSON.parse(text); root.steam = r.steam; root.other = r.other; if (JSON.stringify(r.items) !== JSON.stringify(root.items)) root.items = r.items } catch (e) {} } } }
    Connections { target: Config.live; function onLibraryChanged() { root.look() } }
    Process { id: frame; property var then; stdout: StdioCollector { onStreamFinished: { let ok = false; try { ok = JSON.parse(text).ok } catch (e) {} frame.then?.(ok) } } }

    // --- bringing it, keeping it current, taking it out -----------------------------------
    function turnOn() { c.on = true; trouble = ""; if (!known || installed || busy) return; _do("install", "install") }
    function turnOff(all) {
        cancel()
        _still(); c.on = false; trouble = ""
        if (all) { if (job.running) job.next = "remove"; else _do("remove", "remove") }
    }
    function update() { if (installed && !busy) _do("update", "install") }
    function check(quiet) { if (installed && !busy) { job.quiet = !!quiet; _do("check", "check") } }
    // Stopping the first download leaves nothing behind; stopping an update leaves the version in use.
    function cancel() {
        if (busy !== "install" && busy !== "update") return
        if (busy === "install") { c.on = false; job.next = "remove" }
        job.stopped = true; job.running = false
    }
    function act(action) { if (action === "actualizar") update(); else if (action === "ajustes" || action === "default") { Shell.close(); Shell.open("settings", { page: "fondos" }) } }
    function _do(name, what) { busy = name; step = ""; part = 0; trouble = ""; if (name !== "check") job.quiet = false; job.stopped = false; job.command = [...tool, what]; job.running = true }
    function _take(r) {
        for (const k of ["installed", "app", "plugin", "latestApp", "latestPlugin", "newer", "size", "checked"]) if (r[k] !== undefined) root[k] = r[k]
        known = true
    }
    Process {
        id: job
        property bool quiet: false
        property bool stopped: false
        property string next: ""
        property var last: ({})
        stdout: SplitParser { onRead: l => {
            let r
            try { r = JSON.parse(l) } catch (e) { return }
            if (r.step === undefined) { job.last = r; return }
            root.step = r.step; root.part = r.part
            if (r.step === "relevo") root._swap = true          // wanted turns false and the player leaves
        } }
        onExited: {
            const what = root.busy, r = last, was = root.newer ? root.latestApp + root.latestPlugin : ""
            last = {}
            root.busy = ""; root.step = ""
            if (!stopped || r.installed !== undefined) root._take(r)
            root._swap = false
            if (next) { const n = next; next = ""; root._do(n, n); return }
            if (stopped) { if (!root.installed) root.c.on = false; return }
            if (what === "update" && r.ok) Notices.settle("live")
            if (r.ok !== true) root.trouble = r.trouble ? Lang.said(r.trouble) : Lang.t("No se pudo completar")
            if (what === "update" && root.c.notify)
                Notices.post(r.ok ? { summary: Lang.t("Fondos animados al día"), body: "waywallen " + root.app + Lang.t(", complemento ") + root.plugin + ".", glyph: "check", transient: true }
                                  : { summary: Lang.t("Los fondos animados no se actualizaron"), body: root.trouble + ".", glyph: "alert", task: "live", hasDefault: true })
            if (what !== "check" || !root.newer) return
            if (root.c.auto && quiet) root.update()
            else if (root.c.notify && quiet && root.latestApp + root.latestPlugin !== root._told) {
                root._told = root.latestApp + root.latestPlugin
                Notices.post({ summary: Lang.t("Hay una versión nueva para los fondos animados"), body: root.news, glyph: "download", task: "live", hasDefault: true,
                               actions: [{ id: "actualizar", text: Lang.t("Actualizar") }, { id: "ajustes", text: Lang.t("Ajustes") }] })
            }
        }
    }
    property string _told: ""
    readonly property string news: [latestApp !== app && latestApp ? "waywallen " + latestApp : "", latestPlugin !== plugin && latestPlugin ? Lang.t("complemento ") + latestPlugin : ""].filter(x => x).join(Lang.t(" y "))
    // Asked at start only by those who use it; for everyone else, when its settings are looked at.
    property bool curious: false
    function peek() { curious = true }
    Process { id: first; command: [...root.tool, "state"]; running: Config.ready && !root.known && (root.c.on || root.curious)
        stdout: StdioCollector { onStreamFinished: { try { root._take(JSON.parse(text)) } catch (e) { return } if (root.c.on && !root.installed && !root.busy) { root._still(); root.c.on = false } } } }

    // Every two days, counted from the last look even across restarts.
    readonly property int days: 2
    Timer {
        running: root.ready && root.c.check && !Shell.locked; repeat: true; triggeredOnStart: false; interval: 1800000
        onTriggered: root._due()
    }
    Timer { running: root.ready && root.c.check; interval: 45000; onTriggered: root._due() }      // not while the desktop is still arriving
    function _due() { if (c.check && Date.now() / 1000 - checked > days * 86400) check(true) }
}
