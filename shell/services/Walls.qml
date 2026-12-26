pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design

// Wallpaper library, assignment, rotation, and the palette pipeline.
Singleton {
    id: root
    property var all: []
    // The originals can be left out; an empty library would be worse, so then they stay.
    readonly property var items: { if (!Config.wallpaper.hideOwn) return all; const l = all.filter(i => !own(i)); return l.length ? l : all }
    function own(i) { return i.folder.startsWith(Paths.wallpapers) }
    property bool scanning: false
    property int total: 0
    property var dirs: []
    property bool busy: false             // palette being generated
    property string error: ""
    property point focus: Qt.point(0.5, 0.5)
    readonly property string current: Config.wallpaper.current || Paths.wallpapers + "/penumbra.jpg"
    signal applied(string path)

    function pathFor(screen) { return Config.wallpaper.perMonitor[screen]?.path || current }
    function fitFor(screen) { return Config.wallpaper.perMonitor[screen]?.fit || Config.wallpaper.fit }
    function offsetFor(screen) { const m = Config.wallpaper.perMonitor[screen]; return Qt.point(m?.x ?? 0.5, m?.y ?? 0.5) }
    function patch(screen, o) {
        const m = Object.assign({}, Config.wallpaper.perMonitor)
        m[screen] = Object.assign({}, m[screen], o)
        for (const k in m[screen]) if (m[screen][k] === null) delete m[screen][k]
        if (!Object.keys(m[screen]).length) delete m[screen]
        Config.wallpaper.perMonitor = m
    }
    // screen "" applies everywhere and clears per-monitor images.
    function apply(path, screen) {
        if (!path) return
        if (screen) {
            patch(screen, { path: path })
            if (screen !== Quickshell.screens[0]?.name) return
        } else {
            const m = {}
            for (const k in Config.wallpaper.perMonitor) { const c = Object.assign({}, Config.wallpaper.perMonitor[k]); delete c.path; if (Object.keys(c).length) m[k] = c }
            Config.wallpaper.perMonitor = m
        }
        Config.wallpaper.current = path
        applied(path)
        retheme()
    }

    // --- palette ------------------------------------------------------------
    property bool _again: false
    function args(image) {
        const t = Config.theme
        return { image: image || current, mode: t.mode, flavor: t.flavor, accent: t.accent, highContrast: t.highContrast, targets: [...t.targets], templates: Paths.templates,
                 palette: t.locked ? t.saved[t.locked] ?? {} : {}, vars: { kittyOpacity: t.kittyOpacity, fontMono: Type.mono, fontText: Type.text, iconBase: t.icons } }
    }
    function retheme() {
        if (!Engine.online || busy) { _again = true; return }
        busy = true
        _again = false
        Engine.call("theme.generate", args(), p => {
            root.busy = false
            root.error = ""
            Theme.adopt(p)
            for (const m of p.problems) console.warn("tema:", m)
            Shell.hypr("package.loaded['noctra.colors']=nil; local ok,n=pcall(require,'noctra'); if ok and n.recolor then n.recolor() end")
            if (root._again) root.retheme()
        }, e => { root.busy = false; root.error = e; console.warn("tema:", e); if (root._again) root.retheme() })
    }
    function preview(image, ok) { Engine.call("theme.preview", args(image), ok, () => {}) }
    function savePalette(name) {
        const s = Object.assign({}, Config.theme.saved), p = Theme.palette
        s[name] = { tokens: p.tokens, ansi: p.ansi, dark: p.dark, light: p.light, mode: p.mode }
        Config.theme.saved = s
        Config.theme.locked = name
    }
    function forgetPalette(name) { const s = Object.assign({}, Config.theme.saved); delete s[name]; Config.theme.saved = s; if (Config.theme.locked === name) Config.theme.locked = "" }
    Connections {
        target: Config.theme
        function onModeChanged() { later.restart() } function onFlavorChanged() { later.restart() } function onAccentChanged() { later.restart() }
        function onHighContrastChanged() { later.restart() } function onLockedChanged() { later.restart() } function onKittyOpacityChanged() { later.restart() }
        function onTargetsChanged() { later.restart() } function onIconsChanged() { later.restart() }
    }
    Connections { target: Config.ui; function onFontMonoChanged() { later.restart() } }
    Timer { id: later; interval: 120; onTriggered: root.retheme() }

    // --- library ------------------------------------------------------------
    function scan() { scanning = true; Engine.call("library.scan", { dirs: [Paths.wallpapers, ...Config.wallpaper.dirs] }, r => root.dirs = r.dirs) }
    function importFiles(files) { Engine.call("library.import", { files: files, dest: Config.wallpaper.dirs[0] ?? "~/Pictures/Wallpapers" }, l => { root.scan(); if (l.length) root.apply(l[0], "") }) }
    function isFavorite(p) { return Config.wallpaper.favorites.includes(p) }
    function toggleFavorite(p) { const f = [...Config.wallpaper.favorites]; const i = f.indexOf(p); i < 0 ? f.push(p) : f.splice(i, 1); Config.wallpaper.favorites = f }
    function setCollection(name, path, on) {
        const c = Object.assign({}, Config.wallpaper.collections), l = [...(c[name] ?? [])]
        const i = l.indexOf(path)
        if (on && i < 0) l.push(path); else if (!on && i >= 0) l.splice(i, 1)
        c[name] = l
        Config.wallpaper.collections = c
    }
    function dropCollection(name) { const c = Object.assign({}, Config.wallpaper.collections); delete c[name]; Config.wallpaper.collections = c }
    function pool() {
        const from = Config.wallpaper.rotateFrom, have = items.map(i => i.path)
        const l = from === "favoritos" ? [...Config.wallpaper.favorites] : from === "todos" ? have : [...(Config.wallpaper.collections[from] ?? [])]
        const ok = l.filter(p => have.includes(p))
        return ok.length ? ok : have
    }
    function shuffle(step) {
        const l = pool()
        if (l.length < 2) return
        if (step) { apply(l[(l.indexOf(current) + step + l.length) % l.length], ""); return }
        let p = current
        while (p === current) p = l[Math.floor(Math.random() * l.length)]
        apply(p, "")
    }
    Connections { target: Config.wallpaper; function onDirsChanged() { if (Engine.online) root.scan() } }
    Connections {
        target: Engine
        function onOnlineChanged() {
            if (!Engine.online) { root.busy = false; return }
            root.scan()
            if (!Theme.palette.tokens || Theme.palette.image !== root.current || root._again) root.retheme()
            // the blurred copy lives in the cache, which anyone may empty
            else Engine.call("files.check", { path: Theme.palette.backdrop ?? "" }, r => { if (!r.exists) root.retheme() })
        }
        function onEvent(name, d) {
            if (name !== "library") return
            root.all = d.items
            root.total = d.total
            root.scanning = !d.done
        }
    }
    Timer { running: Config.wallpaper.rotate && !Shell.locked; repeat: true; interval: Math.max(1, Config.wallpaper.rotateMinutes) * 60000; onTriggered: root.shuffle(0) }

    // --- optional online source (wallhaven.cc, SFW only) ----------------------
    property var remote: []
    property string remoteState: ""
    property string fetching: ""
    function search(q) {
        if (!Config.wallpaper.online) return
        remoteState = "buscando"
        const base = Quickshell.env("NOCTRA_WALLHAVEN") || "https://wallhaven.cc"
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            if (x.status !== 200) { root.remoteState = "wallhaven no responde" + (x.status ? " (" + x.status + ")" : ""); return }
            try {
                root.remote = JSON.parse(x.responseText).data.map(w => ({ id: w.id, path: w.path, thumb: w.thumbs.large, w: w.dimension_x, h: w.dimension_y, colors: w.colors }))
                root.remoteState = root.remote.length ? "" : "sin resultados"
            } catch (e) { root.remoteState = "respuesta inesperada" }
        }
        x.open("GET", base + "/api/v1/search?purity=100&categories=100&sorting=relevance&atleast=1920x1080&q=" + encodeURIComponent(q || Config.wallpaper.onlineQuery))
        x.send()
    }
    function download(w) {
        if (dl.running) return
        fetching = w.id
        const dir = (Config.wallpaper.dirs[0] ?? "~/Pictures/Wallpapers").replace(/^~/, Paths.home)
        dl.target = dir + "/wallhaven-" + w.id + "." + w.path.split(".").pop().replace(/[^a-z]/g, "")
        dl.command = ["sh", "-c", 'mkdir -p "$1" && curl -fsSL --max-filesize 60000000 --max-time 90 -o "$2.part" -- "$3" && mv "$2.part" "$2"', "sh", dir, dl.target, w.path]
        dl.running = true
    }
    Process { id: dl; property string target; onExited: c => { root.fetching = ""; if (c === 0) { root.scan(); root.apply(target, "") } else root.remoteState = "descarga fallida" } }
}
