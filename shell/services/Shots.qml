pragma Singleton
import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import qs.core

// Screenshots. grim freezes the screens into memory-backed files; choosing is
// done over that still, so what you saw is what you get. noctrad cuts and saves.
Singleton {
    id: root
    readonly property string folder: Config.capture.folder ? Config.capture.folder.replace(/^~(?=\/|$)/, Paths.home)
        : decodeURIComponent(String(StandardPaths.writableLocation(StandardPaths.PicturesLocation)).replace(/^file:\/\//, "")) + "/Capturas"
    // Someone new, in English, gets a folder they can read. Nobody's folder moves later.
    function english() { if (!Config.capture.folder) Config.capture.folder = folder.replace(/Capturas$/, "Screenshots") }
    property bool open: false              // choosing, over the frozen screens
    property string mode: "sector"         // sector | ventana | pantalla
    property string home: ""               // screen that has the keyboard and the bar
    property var frames: ({})              // screen name -> file
    property var windows: []               // in sight, topmost first, in global coordinates
    readonly property var modes: [{ id: "sector", text: Lang.t("Sector") }, ...(Shell.onHyprland ? [{ id: "ventana", text: Lang.t("Ventana") }] : []), { id: "pantalla", text: Lang.t("Pantalla") }]
    signal taken(string screen, rect area, real radius)

    property int _n: 0
    property var _then: null
    property var _give: null
    property var _fail: null
    readonly property bool lent: _give !== null      // the area is for someone else: nothing is kept

    // Pick by hand. The same key again puts it away.
    function choose(what) {
        if (Shell.locked) return
        if (open) { cancel(); return }
        const m = modes.some(x => x.id === what) ? what : modes.some(x => x.id === Config.capture.mode) ? Config.capture.mode : "sector"
        _freeze(Quickshell.screens.map(s => s.name), () => { mode = m; open = true })
    }
    // Straight away: the screen in use, or its active window.
    function snap(what) {
        if (Shell.locked) return
        const s = Shell.focusedScreen()
        if (!s) return
        if (open) cancel()
        _freeze([s.name], () => {
            if (what === "pantalla") { shoot(s.name, Qt.rect(0, 0, s.width, s.height), 0); return }
            const w = windows.find(w => w.active)
            if (!w) { _toss(); Notices.post({ summary: Lang.t("No hay ninguna ventana activa"), body: Lang.t("Super + Mayús + C permite elegir otra cosa que capturar."), glyph: "crop", category: "captura", transient: true }); return }
            shootWindow(w)
        })
    }
    // Drawing an area for another purpose: then(screen, area), or then() if it was dropped.
    function borrow(then) {
        if (open) cancel()
        _freeze(Quickshell.screens.map(s => s.name), () => { mode = "sector"; _give = then; open = true }, then)
    }
    Connections { target: Shell; function onLockedChanged() { if (Shell.locked && root.open) root.cancel() } }      // what was frozen would be old by then
    function cancel() { const g = _give; _give = null; open = false; _toss(); g?.() }
    function turn(d) { if (lent) return; const i = modes.findIndex(m => m.id === mode); setMode(modes[(i + d + modes.length) % modes.length].id) }
    function setMode(m) { if (!lent && modes.some(x => x.id === m)) { mode = m; Config.capture.mode = m } }

    function local(w, s) {                  // a window's place on a screen, clipped to it
        const x = Math.max(0, w.x - s.x), y = Math.max(0, w.y - s.y)
        return Qt.rect(x, y, Math.min(s.width, w.x - s.x + w.w) - x, Math.min(s.height, w.y - s.y + w.h) - y)
    }
    function shootWindow(w) {
        const s = Quickshell.screens.find(s => s.name === w.screen)
        if (!s) return
        const r = local(w, s)
        shoot(s.name, r, r.width === w.w && r.height === w.h ? w.radius : 0)
    }
    function shoot(name, area, radius) {
        const r = Qt.rect(area.x, area.y, area.width, area.height)      // a copy: the original follows the pointer, and closing empties it
        const s = Quickshell.screens.find(s => s.name === name), c = Config.capture
        if (!s || !frames[name] || r.width < 1 || r.height < 1) { cancel(); return }
        const files = Object.values(frames)
        if (lent) { const g = _give; _give = null; open = false; _toss(); g(name, r); return }
        open = false
        taken(name, r, radius)
        Sounds.play("captura")
        Engine.call("shot.save", { frame: frames[name], area: [r.x, r.y, r.width, r.height], stage: [s.width, s.height], radius: radius * _power / 2, power: _power,      // Hyprland widens the corner by its own exponent
                                   dir: c.save ? folder : "", copy: c.copy || !c.save },
            d => { _bin(files); _tell(d) },
            e => { _bin(files); Notices.post({ summary: Lang.t("La captura no salió"), body: e, glyph: "crop", category: "captura" }) })
    }
    function _tell(d) {
        const size = d.w + " × " + d.h, where = Paths.pretty(folder)
        const o = { summary: d.path ? (d.copied ? Lang.t("Captura guardada y copiada") : Lang.t("Captura guardada")) : d.copied ? Lang.t("Captura copiada") : Lang.t("La captura no salió"),
                    body: d.trouble ? Lang.t("No está en disco: ") + Lang.said(d.trouble) : d.path ? size + Lang.t(" en ") + where : d.copied ? size + Lang.t(", lista para pegar") : Lang.t("El compositor no da acceso al portapapeles."),
                    glyph: "crop", category: "captura", silent: true, counts: false, image: Paths.url(d.path || d.kept) }
        if (d.path) Object.assign(o, { file: d.path, hasDefault: true, actions: [{ id: "abrir", text: Lang.t("Abrir") }, { id: "carpeta", text: Lang.t("Ver en la carpeta") }, { id: "borrar", text: Lang.t("Borrar") }] })
        else o.transient = true
        Notices.post(o)
    }

    // --- freezing ------------------------------------------------------------------
    readonly property string _dir: Paths.runtime + "/shots"
    property real _power: 2
    function _freeze(names, then, fail) {
        if (grab.running || settle.running) { fail?.(); return }
        const ours = Notices.toasts.filter(t => t.category === "captura")
        for (const t of ours) Notices.lapse(t.id)
        _toss()
        _n++; _then = then; _fail = fail ?? null; home = Shell.focusedScreen()?.name ?? names[0]
        grab.names = names
        settle.interval = ours.length ? 90 : 1          // the last shot's notice must not appear in this one
        settle.start()
    }
    Timer { id: settle; onTriggered: grab.running = true }
    Process {
        id: grab
        property var names: []
        command: ["sh", "-c", `umask 077; d=$1; n=$2; c=$3; h=$4; shift 4; mkdir -p "$d"
[ "$n" = 1 ] && rm -f -- "$d"/*.ppm      # left by a shell that ended half way
command -v grim >/dev/null || { echo falta; exit; }
p=; for o; do grim $c -t ppm -o "$o" "$d/$n-$o.ppm" & p="$p $!"; done
if [ "$h" = 1 ]; then for q in clients monitors "getoption decoration:rounding" "getoption decoration:rounding_power"; do hyprctl -j $q | tr -d '\\n'; echo; done; fi
for x in $p; do wait "$x" || { echo mal; exit; }; done; echo bien`, "shots", root._dir, String(root._n), Config.capture.pointer ? "-c" : "", Shell.onHyprland ? "1" : "0", ...names]
        // The verdict travels with the output: the exit can be known before the last line is read.
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n"), end = l.pop()
            const then = root._then, f = {}
            const fail = root._fail
            root._then = null; root._fail = null
            for (const n of grab.names) f[n] = root._dir + "/" + root._n + "-" + n + ".ppm"
            if (end !== "bien") {
                root._bin(Object.values(f)); fail?.()
                Notices.post({ summary: Lang.t("No se pudo capturar la pantalla"), body: end === "falta" ? Lang.t("Falta el programa grim. «noctra update» lo instala.") : Lang.t("El compositor no entregó la imagen."), glyph: "crop", category: "captura" })
                return
            }
            root.windows = Shell.onHyprland ? root._sight(l) : []
            root.frames = f
            then?.()
        } }
    }
    function _sight(l) {
        try {
            const clients = JSON.parse(l[0]), mons = JSON.parse(l[1]), round = JSON.parse(l[2]).int ?? 0
            _power = JSON.parse(l[3]).float ?? 2
            const out = []
            for (const c of clients) {
                const m = mons.find(m => m.id === c.monitor)
                if (!m || !c.mapped || c.hidden) continue
                const aside = !!m.specialWorkspace?.id && c.workspace.id === m.specialWorkspace.id
                if (!aside && c.workspace.id !== m.activeWorkspace.id && !c.pinned) continue
                out.push({ x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1], screen: m.name, name: (DesktopEntries.heuristicLookup(c.class)?.name || c.class) + (c.title.length > 2 ? ", " + c.title : ""), app: c.class, active: c.focusHistoryID === 0,
                           radius: c.fullscreen === 2 ? 0 : round, rank: (aside ? 0 : c.fullscreen ? 1 : c.floating ? 2 : 3) * 10000 + c.focusHistoryID })
            }
            return out.sort((a, b) => a.rank - b.rank)
        } catch (e) { console.warn("capturas: " + e); return [] }
    }
    function _bin(files) { if (files.length) Quickshell.execDetached(["sh", "-c", 'sleep 2; rm -f -- "$@"', "shots", ...files]) }      // the farewell still shows them
    function _toss() { _bin(Object.values(frames)); frames = {} }
}
