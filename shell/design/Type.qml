pragma Singleton
import QtQuick
import Quickshell
import qs.core

// Two voices: a display cut for time, titles and figures, and a text cut for
// everything that is read. Hierarchy comes from size and tone, never from
// capitals or letter-spacing.
Singleton {
    readonly property var _have: Qt.fontFamilies()
    function pick(list) { for (const f of list) if (_have.includes(f)) return f; return "sans-serif" }

    readonly property string text: pick([Config.ui.fontText, "Mona Sans", "Inter", "Adwaita Sans", "Noto Sans"])
    readonly property string display: text === "Mona Sans" ? pick(["Mona Sans Display", "Mona Sans"]) : text
    readonly property string mono: pick([Config.ui.fontMono, "Monaspace Neon Var", "Monaspace Neon", "JetBrains Mono", "Adwaita Mono", "Hack", "monospace"])

    readonly property real k: Theme.k
    readonly property int caption: Math.round(13 * k)
    readonly property int body: Math.round(15 * k)
    readonly property int lead: Math.round(18 * k)
    readonly property int title: Math.round(26 * k)
    readonly property int head: Math.round(44 * k)
    readonly property int display1: Math.round(76 * k)
    readonly property int giant: Math.round(236 * k)
}
