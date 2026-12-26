pragma Singleton
import QtQuick
import Quickshell
import qs.core

Singleton {
    id: root
    readonly property date now: clock.date
    property int seconds: 0               // holders that need second precision
    readonly property var es: Qt.locale("es_ES")
    readonly property string hh: Qt.formatTime(now, "HH")
    readonly property string mm: Qt.formatTime(now, "mm")
    readonly property string ss: Qt.formatTime(now, "ss")
    readonly property string time: hh + ":" + mm
    readonly property string weekday: es.dayName(now.getDay(), Locale.LongFormat)
    readonly property string month: es.standaloneMonthName(now.getMonth(), Locale.LongFormat)
    readonly property string date: weekday + ", " + now.getDate() + " de " + month
    SystemClock { id: clock; precision: root.seconds > 0 ? SystemClock.Seconds : SystemClock.Minutes }
    function ago(ms) {
        const s = (now.getTime() - ms) / 1000
        if (s < 60) return "ahora"
        if (s < 3600) return Math.floor(s / 60) + " min"
        const d = new Date(ms)
        if (d.toDateString() === now.toDateString()) return Qt.formatTime(d, "HH:mm")
        const days = Math.ceil((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - d) / 86400000)
        return days === 1 ? "ayer " + Qt.formatTime(d, "HH:mm") : d.getDate() + " " + es.standaloneMonthName(d.getMonth(), Locale.ShortFormat)
    }
}
