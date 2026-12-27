pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Things to remember, newest first. One per line in a plain text file that
// never leaves this machine.
Singleton {
    id: root
    property var list: []                 // [{ id, text }]
    property var gone: null               // the last one removed, while it can still come back
    property int _id: 0
    function _mk(text) { return { id: ++_id, text: text } }
    function _clean(text) { return text.replace(/\s+/g, " ").trim() }
    function _set(l) { list = l; file.setText(l.map(n => n.text + "\n").join("")) }

    function add(text) { const t = _clean(text); if (t) _set([_mk(t), ...list]) }
    function edit(id, text) {
        const t = _clean(text), old = list.find(n => n.id === id)
        if (!old || t === old.text) return
        if (t) _set(list.map(n => n.id === id ? { id: id, text: t } : n)); else drop(id)
    }
    function drop(id) {
        const at = list.findIndex(n => n.id === id)
        if (at < 0) return
        gone = { note: list[at], at: at }; regret.restart()
        _set(list.filter(n => n.id !== id))
    }
    function undo() {
        if (!gone) return
        const l = list.slice(); l.splice(gone.at, 0, gone.note); gone = null
        _set(l)
    }
    Timer { id: regret; interval: 7000; onTriggered: root.gone = null }
    FileView {
        id: file
        path: Paths.state + "/notes.txt"
        printErrors: false; blockLoading: true; atomicWrites: true
        onLoaded: if (!root.list.length) root.list = text().split("\n").map(root._clean).filter(t => t).map(root._mk)
    }
}
