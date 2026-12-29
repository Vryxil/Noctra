pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.core

// org.freedesktop.Notifications server, toast queue and persistent history.
Singleton {
    id: root
    property var history: []              // newest first; plain objects
    property var toasts: []               // subset currently floating
    // Unread is what is still in the history and nobody has looked at: a notice that
    // goes away, whoever takes it, stops counting by itself.
    property var _fresh: []               // entry ids
    readonly property var pending: history.filter(h => _fresh.includes(h.id))
    readonly property int unread: pending.length
    function seen() { if (_fresh.length) _fresh = [] }
    function _read(id) { if (_fresh.includes(id)) _fresh = _fresh.filter(x => x !== id) }
    property var _live: ({})              // entry id -> Notification
    property int _seq: 0
    readonly property bool dnd: Config.notifications.dnd || Config.notifications.dndUntil > Clock.now.getTime()
    readonly property int toastMax: 4

    // Nothing interrupts a full screen or a locked one. What arrived meanwhile
    // is told once, in a single notice, on the way out.
    readonly property bool hushed: Shell.locked || (Config.notifications.quietFull && Shell.filled)
    property var missed: []               // { id, app }, one per notice
    property bool _wasLocked: false
    onHushedChanged: { if (hushed) { after.stop(); toasts = toasts.filter(t => t.urgency === 2) } else after.restart(); if (Shell.locked) _wasLocked = true }
    Connections { target: Shell; function onLockedChanged() { if (Shell.locked) root._wasLocked = true } }
    Timer {
        id: after; interval: 900          // passing through is not leaving
        onTriggered: {
            const m = root.missed.filter(x => root._fresh.includes(x.id) && root.history.some(h => h.id === x.id)).map(x => x.app), locked = root._wasLocked
            root.missed = []; root._wasLocked = false
            if (!m.length || root.dnd) return
            const per = {}
            for (const a of m) per[a] = (per[a] ?? 0) + 1
            root.post({ summary: m.length === 1 ? Lang.t("Tienes un aviso sin ver") : Lang.t("Tienes ") + m.length + Lang.t(" avisos sin ver"), glyph: "bell", transient: true, silent: locked, timeout: 9000,
                        body: Object.keys(per).slice(0, 4).map(a => per[a] > 1 ? a + " (" + per[a] + ")" : a).join(", "), actions: [{ id: "ver", text: Lang.t("Ver") }], goes: "notifications", counts: false })
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        inlineReplySupported: true
        // "sound": the server is the one that sounds. Programs that ask, Telegram among
        // them, then keep quiet, or send suppress-sound when theirs is off.
        extraHints: ["x-canonical-private-synchronous", "sound"]
        onNotification: n => {
            n.tracked = true
            root._receive(n)
        }
    }

    function categoryOf(n) {
        if (n.urgency === NotificationUrgency.Critical) return "critico"
        const c = String(n.hints?.category ?? ""), who = (n.appName + " " + n.desktopEntry).toLowerCase()
        if (/^(im|email|call|presence)/.test(c) || /telegram|discord|signal|whatsapp|slack|thunderbird|element|matrix|mail|teams/.test(who)) return "mensaje"
        if (/spotify|mpd|mpv|vlc|music|rhythmbox/.test(who)) return "medios"
        return "sistema"
    }
    function clean(s) { return String(s ?? "").replace(/<img[^>]*>/gi, "").replace(/<(?!\/?(b|i|u|a)\b)[^>]*>/gi, "").trim() }
    function _iconPath(n) {
        if (n.image && !n.image.startsWith("image://")) return n.image
        const i = n.appIcon || DesktopEntries.heuristicLookup(n.desktopEntry || n.appName)?.icon || ""
        if (!i) return ""
        return i.startsWith("/") || i.startsWith("file:") ? i : Quickshell.iconPath(i, true)
    }
    function _receive(n) {
        // Synchronous hints (volume popups and the like) replace their predecessor.
        const sync = n.hints?.["x-canonical-private-synchronous"] ?? ""
        const old = history.find(h => h.nid === n.id && _live[h.id]) ?? (sync ? history.find(h => h.sync === sync) : null)
        const id = old?.id ?? (Date.now() + "-" + (_seq++))
        const e = {
            id: id, nid: n.id, sync: sync, time: Date.now(), app: n.appName || Lang.t("Aplicación"), desktop: n.desktopEntry,
            summary: clean(n.summary), body: clean(n.body), icon: _iconPath(n), image: n.image,
            urgency: n.urgency === NotificationUrgency.Critical ? 2 : n.urgency === NotificationUrgency.Low ? 0 : 1,
            category: categoryOf(n), transient: n.transient, resident: n.resident, progress: n.hints?.value ?? -1,
            actions: n.actions.map(a => ({ id: a.identifier, text: a.text })).filter(a => a.id !== "default"),
            hasDefault: n.actions.some(a => a.identifier === "default"),
            reply: n.hasInlineReply, replyHint: n.inlineReplyPlaceholder || Lang.t("Responder"), timeout: n.expireTimeout, silent: n.hints?.["suppress-sound"] === true
        }
        _live[id] = n
        // Taken back by its own program: it was read there. A message read is
        // a message done with; anything else stays in the history, no longer new.
        n.closed.connect(why => {
            delete root._live[id]
            const back = why === NotificationCloseReason.CloseRequested
            if (back) root._read(id)
            root._drop(id)
            if (back && e.category === "mensaje") { root.history = root.history.filter(h => h.id !== id); store.restart() } else root._strip(id)
        })
        _add(e)
    }
    // Shell-made notices share the same path as everybody else's.
    // What a task said before stops being true when it speaks again or is done.
    function settle(task) { toasts = toasts.filter(t => t.task !== task); history = history.filter(h => h.task !== task); store.restart() }
    function post(o) {
        if (o.task) settle(o.task)
        const id = Date.now() + "-" + (_seq++)
        _add(Object.assign({ id: id, nid: -1, sync: "", time: Date.now(), app: "NOCTRA", desktop: "", summary: "", body: "", icon: "", image: "", glyph: "info", urgency: 1,
                             category: "sistema", transient: false, progress: -1, actions: [], hasDefault: false, reply: false, timeout: -1, silent: false }, o))
        return id
    }
    function _add(e) {
        if (Config.notifications.muted.includes(e.app)) { if (e.transient) _free(e.id); else { _keep(e); store.restart() } return }
        _keep(e)
        const loud = !dnd || e.urgency === 2
        const held = hushed && e.urgency !== 2
        if (Shell.active !== "notifications") {
            if (e.counts !== false) _fresh = [e.id, ..._fresh.filter(x => x !== e.id && history.some(h => h.id === x))]
            if (held && !e.transient && !e.file) missed = [...missed.filter(x => x.id !== e.id), { id: e.id, app: e.app }]
            if (loud && !held) toasts = [e, ...toasts.filter(t => t.id !== e.id)].slice(0, toastMax)
        }
        if (loud && !e.silent && !held && !Shell.locked) Sounds.play(e.category)
        store.restart()
    }
    // What no longer fits is let go in the server too; otherwise it would hold on to
    // it, picture included, until the program that sent it is closed.
    function _keep(e) {
        const all = [e, ...history.filter(h => h.id !== e.id)], max = Config.notifications.max
        history = all.slice(0, max)
        for (const h of all.slice(max)) _free(h.id)
    }
    function _free(id) { const n = _live[id]; delete _live[id]; if (n) Qt.callLater(() => n?.expire()) }
    function _drop(id) { if (toasts.some(t => t.id === id)) toasts = toasts.filter(t => t.id !== id) }
    // Once the sender is gone its actions can no longer be invoked.
    function _strip(id) {
        const i = history.findIndex(h => h.id === id)
        if (i < 0) return
        if (history[i].transient) { history = history.filter(h => h.id !== id); return }
        if (history[i].file || history[i].task) return      // its actions work without a program behind
        if (!history[i].actions.length && !history[i].hasDefault && !history[i].reply) return
        const c = history.slice()
        c[i] = Object.assign({}, c[i], { actions: [], hasDefault: false, reply: false })
        history = c
    }
    function lapse(id) { _drop(id); const h = history.find(x => x.id === id); if (h?.transient) { _live[id]?.expire(); history = history.filter(x => x.id !== id) } }
    function dismiss(id) { _drop(id); const n = _live[id]; delete _live[id]; history = history.filter(h => h.id !== id); n?.dismiss(); store.restart() }
    function clear() { const l = _live; _live = {}; toasts = []; history = []; _fresh = []; for (const k in l) l[k].dismiss(); store.restart() }
    function clearApp(app) { for (const h of history.filter(h => h.app === app)) dismiss(h.id) }
    function invoke(id, action) {
        const n = _live[id], h = history.find(x => x.id === id)
        if (h?.file) {
            if (action === "borrar") { Shell.run(["gio", "trash", "--", h.file]); dismiss(id) }
            else if (action === "carpeta") { Shell.run(["dbus-send", "--session", "--dest=org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems", "array:string:" + Paths.url(h.file), "string:"]); lapse(id); if (Shell.active === "notifications") Shell.close() }
            else { Shell.run(["xdg-open", h.file]); lapse(id); if (Shell.active === "notifications") Shell.close() }
            return
        }
        if (h?.task === "live") { dismiss(id); Live.act(action); return }
        if (h?.goes) { lapse(id); Shell.open(h.goes); return }
        const a = n?.actions.find(x => x.identifier === action)
        if (!a) return
        a.invoke()
        if (!h?.resident) dismiss(id)
    }
    function reply(id, text) { _live[id]?.sendInlineReply(text); dismiss(id) }
    function setDnd(minutes) {     // 0: off, -1: until turned off
        Config.notifications.dnd = minutes < 0
        Config.notifications.dndUntil = minutes > 0 ? Date.now() + minutes * 60000 : 0
        if (dnd) toasts = toasts.filter(t => t.urgency === 2)
    }

    Timer {
        id: store; interval: 900
        onTriggered: file.setText(JSON.stringify(root.history.filter(h => !h.transient).map(h => h.file || h.task ? h : Object.assign({}, h, { actions: [], hasDefault: false, reply: false, image: h.image?.startsWith("image://") ? "" : h.image }))))
    }
    FileView {
        id: file
        path: Paths.state + "/notifications.json"
        printErrors: false
        blockLoading: true
        onLoaded: {
            if (root.history.length) return
            try { const limit = Date.now() - Config.notifications.keepDays * 86400000; root.history = JSON.parse(text()).filter(h => h.time > limit) } catch (e) {}
        }
    }
}
