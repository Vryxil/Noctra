pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design
import "words.js" as Words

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
    property int chance: 0                // transition drawn by lot: the same one on every screen
    readonly property string current: Config.wallpaper.current || Paths.wallpapers + "/penumbra.jpg"
    signal applied(string path)

    function pathFor(screen) { return Config.wallpaper.perMonitor[screen]?.path || current }
    // How wide a picture has to be read to cover, seen that close, every screen that
    // shows it: one size for all, so it is read once. 0 is whole: up to 5K that is
    // quicker than fitting it, and what is not in the library has no known size.
    function widthFor(path, near) {
        const i = all.find(i => i.path === path)
        return i && i.w * i.h > 16e6 ? Math.min(i.w, Math.ceil(Math.max(0, ...Quickshell.screens.filter(s => pathFor(s.name) === path).map(s => near * s.devicePixelRatio * Math.max(s.width, s.height * i.w / i.h))))) : 0
    }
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
        chance = Math.floor(Math.random() * 3)
        Live.left(screen)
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
        return { image: image || current, mode: t.mode, flavor: t.flavor, accent: t.accent, highContrast: t.highContrast, targets: [...t.targets, ...(Config.pointer.on ? ["pointer"] : [])], templates: Paths.templates,
                 palette: t.locked ? t.saved[t.locked] ?? {} : {}, vars: { kittyOpacity: t.kittyOpacity, fontMono: Type.mono, fontText: Type.text, iconBase: t.icons, lang: Config.locale.language === "auto" ? "" : Lang.code } }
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
    Connections { target: Config.pointer; function onOnChanged() { if (Config.pointer.on) later.restart() } }
    Connections { target: Config.ui; function onFontMonoChanged() { later.restart() } }
    Connections { target: Config.locale; function onLanguageChanged() { later.restart() } }      // the login screen speaks it too
    Timer { id: later; interval: 120; onTriggered: root.retheme() }

    // --- library ------------------------------------------------------------
    function scan() { scanning = true; Engine.call("library.scan", { dirs: [Paths.wallpapers, ...Config.wallpaper.dirs, ...(Config.wallpaper.online || Config.wallpaper.downloads ? [downloads] : [])] }, r => root.dirs = r.dirs) }
    function importFiles(files) { Engine.call("library.import", { files: files, dest: Config.wallpaper.dirs[0] ?? "~/Pictures/Wallpapers" }, l => { root.scan(); if (l.length) root.apply(l[0], "") }) }
    // For good, the trash is not involved. NOCTRA's own would be back with the next
    // update, and those from Wallpaper Engine are Steam's to remove.
    function erasable(i) { return !!i && !!i.folder && !own(i) }
    signal changing()                     // the library is about to be another list
    function erase(path) {
        Engine.call("library.erase", { path: path, own: Paths.wallpapers }, () => { root._forget(path); root.scan() },
                    e => { const why = Lang.said(e); Notices.post({ summary: Lang.t("No se pudo eliminar el fondo"), body: why[0].toUpperCase() + why.slice(1) + ".", glyph: "alert", transient: true }); root.scan() })
    }
    // Nothing may keep pointing at a picture that is no longer there.
    function _forget(path) {
        const w = Config.wallpaper, c = {}
        changing()
        all = all.filter(i => i.path !== path)
        if (w.favorites.includes(path)) w.favorites = [...w.favorites].filter(p => p !== path)
        for (const k in w.collections) c[k] = w.collections[k].filter(p => p !== path)
        if (JSON.stringify(c) !== JSON.stringify(w.collections)) w.collections = c
        for (const k in w.perMonitor) if (w.perMonitor[k].path === path) patch(k, { path: null })
        if (Config.live.before === path) Config.live.before = ""
        if (w.current === path) { w.current = Paths.wallpapers + "/penumbra.jpg"; retheme() }
    }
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
        if (Config.wallpaper.rotateFrom === "wallpaper engine" && Live.ready && Live.items.length) { Live.shuffle(step); return }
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
            if (!Theme.palette.tokens || Theme.palette.image !== root.current || (Config.pointer.on && !Theme.palette.pointer) || root._again) root.retheme()
            // the blurred copy lives in the cache, which anyone may empty
            else Engine.call("files.check", { path: Theme.palette.backdrop ?? "" }, r => { if (!r.exists) root.retheme() })
        }
        function onEvent(name, d) {
            if (name !== "library") return
            root.changing()
            root.all = d.items
            root.total = d.total
            root.scanning = !d.done
        }
    }
    Timer { running: Config.wallpaper.rotate && !Shell.locked; repeat: true; interval: Math.max(1, Config.wallpaper.rotateMinutes) * 60000; onTriggered: root.shuffle(0) }

    // --- optional online source (wallhaven.cc, SFW only) ----------------------
    property var remote: []
    property string remoteState: ""       // what to tell when there is nothing to look at
    property string trouble: ""           // the last thing that went wrong
    property bool searching: false
    property string typed: ""             // what is in the field
    property string asked: ""             // what was looked for: that, or the search to start with, or nothing at all
    property bool begun: false
    property string sought: ""            // the words that found something
    property int remoteTotal: 0
    property string fetching: ""
    property string fetched: ""           // for which screen
    property var lost: null               // the picture that could not be downloaded
    readonly property string downloads: Config.wallpaper.downloads || Config.wallpaper.dirs[0] || "~/Pictures/Wallpapers"
    readonly property bool translated: sought !== "" && sought !== asked && !_literal && !Lang.en && Words.english(asked) !== asked
    signal found()
    property var _ways: []                // still to ask, see words.js
    property string _way: ""
    property int _next: 1
    property bool _more: false
    property bool _literal: false
    property var _call: null

    // Only relevance needs words. The other orders have something to show without them.
    readonly property string order: Config.wallpaper.onlineOrder

    function search(text, literal) {
        if (!Config.wallpaper.online) return
        typed = (text || "").trim()
        const t = typed || (order === "relevance" ? Config.wallpaper.onlineQuery : "")
        if (begun && t === asked && !!literal === _literal && (searching || remote.length) && !trouble) return
        _stop()
        begun = true; asked = t; _literal = !!literal; _ways = Words.ways(t, _literal || Lang.en); _more = false; trouble = ""; lost = null; sought = ""; remoteTotal = 0
        _open(true)
    }
    function again() { if (lost) { download(lost, fetched); return } begun = false; search(typed, _literal) }
    function _anew() { lost = null; if (begun) again() }
    // The next page and, past the last one, the next way of asking. "Any word" is a last resort, not a tail.
    function more() { if (searching || (trouble && !lost) || !remote.length) return; if (_more) _ask(false); else if (_ways.length && !_ways[0].includes(" | ")) _open(false) }
    function _open(first) { _way = _ways[0]; _ways = _ways.slice(1); _next = 1; _ask(first) }
    function _stop() { wait.stop(); late.stop(); const x = _call; _call = null; if (x) x.abort(); searching = false }
    function _fail(first, why) { searching = false; trouble = why; if (first) { remote = []; remoteState = why } }
    function _ask(first) {
        const base = Quickshell.env("NOCTRA_WALLHAVEN") || "https://wallhaven.cc", x = new XMLHttpRequest()
        _call = x; searching = true
        late.first = first; late.restart()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || root._call !== x) return     // a newer question is on its way
            root._call = null; late.stop()
            if (x.status === 429) { root._fail(first, Lang.t("Wallhaven pide una pausa")); wait.restart(); return }
            if (x.status !== 200) { root._fail(first, x.status ? Lang.t("Wallhaven no responde (") + x.status + ")" : Lang.t("Sin conexión con wallhaven.cc")); return }
            let r
            try { r = JSON.parse(x.responseText); r.data.length } catch (e) { root._fail(first, Lang.t("Wallhaven respondió algo inesperado")); return }
            const have = first ? [] : root.remote, ids = new Set(have.map(w => w.id))
            const l = r.data.filter(w => !ids.has(w.id)).map(w => ({ id: w.id, path: w.path, thumb: w.thumbs.large, w: w.dimension_x, h: w.dimension_y, colors: w.colors }))
            root._more = r.meta.current_page < r.meta.last_page
            root._next = r.meta.current_page + 1
            if (l.length && !root.sought && !root.remoteTotal) { root.sought = root._way; root.remoteTotal = r.meta.total }
            if (first && !l.length && (root._more || root._ways.length)) { root._more ? root._ask(true) : root._open(true); return }
            root.searching = false
            root.remote = have.concat(l)
            root.remoteState = root.remote.length ? "" : root.asked ? Lang.t("Nada con esas palabras") : Lang.t("Nada por aquí")
            if (first) root.found()
            if (root.remote.length < 12) root.more()
        }
        x.open("GET", base + "/api/v1/search?purity=100&categories=" + Config.wallpaper.onlineKind + "&sorting=" + order + (order === "toplist" ? "&topRange=" + Config.wallpaper.onlineRange : "")
            + "&atleast=1920x1080&ratios=landscape&page=" + _next + (_way ? "&q=" + encodeURIComponent(_way) : ""))
        x.send()
    }
    Timer { id: late; property bool first; interval: 15000; onTriggered: { root._stop(); root._fail(first, Lang.t("Wallhaven tarda demasiado")) } }
    Timer { id: wait; interval: 15000; onTriggered: root.again() }
    Connections {
        target: Config.wallpaper
        function onOnlineKindChanged() { root._anew() }
        function onOnlineRangeChanged() { if (root.order === "toplist") root._anew() }
        function onDownloadsChanged() { if (Engine.online) root.scan() }
        function onOnlineChanged() { if (!Config.wallpaper.online) { root._stop(); root.remote = []; root.begun = false; root.typed = ""; root.asked = ""; root.trouble = "" } if (Engine.online) root.scan() }
    }
    onOrderChanged: _anew()
    function download(w, screen) {
        if (dl.running) return
        fetching = w.id; fetched = screen || ""; trouble = ""; lost = w
        const dir = downloads.replace(/^~/, Paths.home)
        dl.target = dir + "/wallhaven-" + w.id + "." + w.path.split(".").pop().replace(/[^a-z]/g, "")
        dl.command = ["sh", "-c", 'mkdir -p "$1" && [ -w "$1" ] || exit 77; [ -s "$2" ] && exit 0; curl -fsSL --max-filesize 60000000 --max-time 90 -o "$2.part" -- "$3" && mv "$2.part" "$2" || { rm -f "$2.part"; exit 1; }', "sh", dir, dl.target, w.path]
        dl.running = true
    }
    Process { id: dl; property string target; onExited: c => {
        root.fetching = ""
        if (c === 0) { root.lost = null; root.scan(); root.apply(target, root.fetched) }
        else root.trouble = c === 77 ? Lang.t("No se puede escribir en ") + root.downloads : Lang.t("No se pudo descargar")
    } }
}
