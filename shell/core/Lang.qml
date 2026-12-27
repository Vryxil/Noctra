pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The language of the shell. Spanish is written in the code itself; any other
// is a book in i18n/, read only when it is in use. A sentence missing from the
// book stays in Spanish: there is never a hole.
Singleton {
    id: root
    // The first of these that says something. "C" says nothing.
    readonly property string system: {
        const l = ["LC_ALL", "LC_MESSAGES", "LANG"].map(v => Quickshell.env(v) || "").find(v => v && !/^(C|POSIX)\b/.test(v)) ?? "es"
        return /^(es|ca|gl|eu|ast)/.test(l) ? "es" : "en"
    }
    readonly property string code: Config.locale.language === "auto" ? system : Config.locale.language === "en" ? "en" : "es"
    readonly property bool en: code === "en"
    readonly property var locale: { const l = Qt.locale(); return l.name.startsWith(code) ? l : Qt.locale(en ? "en_US" : "es_ES") }

    FileView { id: file; path: Quickshell.shellPath("i18n/en.json"); preload: false; blockLoading: true }
    readonly property var _book: {
        if (!en) return null
        try { return JSON.parse(file.text()) } catch (e) { console.warn("i18n:", e); return null }
    }

    // t("hace %1 min", 5)
    function t(text, ...values) {
        const s = _book?.[text] ?? text
        return values.length ? s.replace(/%([1-9])/g, (m, n) => values[n - 1] ?? m) : s
    }
    // Words that come from the engine or a helper: a known sentence, or a known
    // beginning followed by a path or a reason.
    function said(text) {
        const b = _book, s = String(text ?? "")
        if (!b || !s) return s
        if (b[s] !== undefined) return b[s]
        for (let i = s.lastIndexOf(" "); i > 0; i = s.lastIndexOf(" ", i - 1)) { const h = b[s.slice(0, i + 1)]; if (h !== undefined) return h + s.slice(i + 1) }
        return s
    }
    // "27 dic", "Dec 27"
    function day(d, year) { return locale.toString(d, en ? "MMM d" + (year ? ", yyyy" : "") : "d MMM" + (year ? " yyyy" : "")) }
    function decimal(s) { return en ? s : s.replace(".", ",") }
}
