pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.design

// The weather of one place, from open-meteo.com. Nothing is asked until a place is
// chosen, nor while nobody looks: the forecast that is kept covers the time between.
Singleton {
    id: root
    readonly property var c: Config.weather
    readonly property bool placed: c.place.lat !== undefined
    readonly property bool ready: c.on && placed
    readonly property string base: Quickshell.env("NOCTRA_METEO")
    readonly property string _spot: placed ? c.place.lat + "," + c.place.lon : ""

    property var data: null               // { spot, at, offset, now, hours, days }
    property bool busy: false
    property string trouble: ""
    property int watchers: 0              // who has it on screen
    onWatchersChanged: look()
    Timer { running: root.watchers > 0 && root.ready; repeat: true; interval: 60000; onTriggered: root.look() }

    // --- what it says -----------------------------------------------------------------
    // Hours come as the clock of the place reads them.
    function epoch(iso) { return Date.parse(iso + ":00Z") - data.offset * 1000 }
    readonly property int _at: { if (!data) return -1; const t = Clock.now.getTime(); let i = -1; while (i + 1 < data.hours.length && epoch(data.hours[i + 1].t) <= t) i++; return i }
    readonly property bool _fresh: data !== null && Clock.now.getTime() - data.at < 3600000      // apart, so the lists do not follow every tick
    readonly property var now: !data || _at < 0 ? null : _fresh ? data.now : data.hours[_at]
    readonly property var ahead: now ? data.hours.slice(_at + 1) : []
    readonly property var days: { if (!now) return []; const today = data.hours[_at].t.slice(0, 10); return data.days.filter(d => d.d >= today) }

    function sky(code, day) {
        if (code <= 1) return day ? "sun" : "moon"
        if (code === 2) return day ? "cloudSun" : "cloudMoon"
        if (code === 3) return "cloud"
        if (code <= 48) return "fog"
        if (code >= 95) return "storm"
        return _snow(code) ? "snow" : code <= 57 ? "drizzle" : "rain"
    }
    function _snow(code) { return code >= 71 && code <= 77 || code === 85 || code === 86 }
    function words(code) {
        return ({ 0: Lang.t("Despejado"), 1: Lang.t("Casi despejado"), 2: Lang.t("Nubes y claros"), 3: Lang.t("Cubierto"), 45: Lang.t("Niebla"), 48: Lang.t("Niebla helada"),
            51: Lang.t("Llovizna"), 53: Lang.t("Llovizna"), 55: Lang.t("Llovizna"), 56: Lang.t("Llovizna helada"), 57: Lang.t("Llovizna helada"),
            61: Lang.t("Lluvia débil"), 63: Lang.t("Lluvia"), 65: Lang.t("Lluvia fuerte"), 66: Lang.t("Lluvia helada"), 67: Lang.t("Lluvia helada"),
            71: Lang.t("Nieve débil"), 73: Lang.t("Nieve"), 75: Lang.t("Nieve fuerte"), 77: Lang.t("Nieve en grano"),
            80: Lang.t("Chubascos débiles"), 81: Lang.t("Chubascos"), 82: Lang.t("Chubascos fuertes"), 85: Lang.t("Chubascos de nieve"), 86: Lang.t("Chubascos de nieve"),
            95: Lang.t("Tormenta"), 96: Lang.t("Tormenta con granizo"), 99: Lang.t("Tormenta con granizo") })[code] ?? ""
    }
    // The next twelve hours in one sentence.
    readonly property string outlook: {
        if (!now) return ""
        const next = ahead.slice(0, 12), wet = now.code >= 51, turn = next.find(h => h.code >= 51 !== wet)
        if (!turn) return !wet ? Lang.t("Sin lluvia en las próximas 12 horas") : _snow(now.code) ? Lang.t("Seguirá nevando las próximas 12 horas") : Lang.t("Seguirá lloviendo las próximas 12 horas")
        const n = Math.max(1, Math.round((epoch(turn.t) - Clock.now.getTime()) / 3600000)), sure = turn.rain >= 60
        const what = wet ? (_snow(now.code) ? Lang.t("Dejará de nevar ") : Lang.t("Dejará de llover ")) : _snow(turn.code) ? (sure ? Lang.t("Nevará ") : Lang.t("Puede nevar "))
            : turn.code >= 95 ? (sure ? Lang.t("Habrá tormenta ") : Lang.t("Puede haber tormenta ")) : sure ? Lang.t("Lloverá ") : Lang.t("Puede llover ")
        return what + (n === 1 ? Lang.t("dentro de una hora") : Lang.t("dentro de %1 horas", n))
    }

    // Always asked in the same measures, so changing them asks for nothing.
    readonly property bool american: Qt.locale().measurementSystem === Locale.ImperialUSSystem
    readonly property string unit: c.unit || (american ? "f" : "c")
    readonly property string wind: c.wind || (american || Qt.locale().measurementSystem === Locale.ImperialUKSystem ? "mph" : "kmh")
    function deg(v) { return Math.round(unit === "f" ? v * 1.8 + 32 : v) + "°" }
    function speed(v) { return wind === "ms" ? Lang.decimal((v / 3.6).toFixed(1)) + " m/s" : wind === "mph" ? Math.round(v / 1.609) + " mph" : Math.round(v) + " km/h" }

    // An hour of the day as if the sun always rose at six and set at eighteen.
    function dial(h) {
        const d = c.on && c.sun ? days[0] : undefined
        if (!d?.rise || !d.set) return h
        const hour = iso => { const t = new Date(epoch(iso)); return t.getHours() + t.getMinutes() / 60 }
        const r = hour(d.rise), s = hour(d.set), long = s - r
        if (!(long > 1 && long < 23)) return h
        return h >= r && h <= s ? 6 + 12 * (h - r) / long : (18 + 12 * ((h - s + 24) % 24) / (24 - long)) % 24
    }

    // --- asking ------------------------------------------------------------------------
    property var _call: null
    function look(now) {
        if (!ready || busy || !(watchers > 0 || now)) return
        if (!now && !trouble && data && Date.now() - data.at < 1200000) return
        busy = true
        const spot = _spot, p = c.place
        _call = _get((base || "https://api.open-meteo.com") + "/v1/forecast?latitude=" + p.lat + "&longitude=" + p.lon + "&timezone=auto&forecast_days=7"
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"
            + "&hourly=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day,precipitation_probability"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset", r => {
            const one = (o, i) => { const v = k => i === undefined ? o[k] : o[k][i]; return { t: v("time"), temp: v("temperature_2m"), feels: v("apparent_temperature"), damp: v("relative_humidity_2m"), wind: v("wind_speed_10m"), code: v("weather_code"), day: v("is_day") === 1 } }
            const D = r.daily
            root.data = { spot: spot, at: Date.now(), offset: r.utc_offset_seconds, now: one(r.current),
                hours: r.hourly.time.map((t, i) => Object.assign(one(r.hourly, i), { rain: r.hourly.precipitation_probability[i] ?? 0 })).filter(h => h.temp !== null && h.code !== null),
                days: D.time.map((t, i) => ({ d: t, code: D.weather_code[i], max: D.temperature_2m_max[i], min: D.temperature_2m_min[i], rain: D.precipitation_probability_max[i] ?? 0, rise: D.sunrise[i], set: D.sunset[i] })).filter(d => d.max !== null && d.min !== null) }
            root.busy = false; root.trouble = ""
            kept.setText(JSON.stringify(root.data))
        }, why => { root.busy = false; root.trouble = why })
    }
    function _get(url, ok, no) {
        const x = new XMLHttpRequest(), limit = late.createObject(root, { call: x })
        let over = false
        const end = f => { if (over) return; over = true; limit.destroy(); f() }
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            end(() => {
                if (x.status !== 200) { no(x.status === 429 ? Lang.t("Open-Meteo pide una pausa") : x.status ? Lang.t("Open-Meteo no responde (") + x.status + ")" : Lang.t("Sin conexión con Open-Meteo")); return }
                try { ok(JSON.parse(x.responseText)) } catch (e) { console.warn("clima:", e); no(Lang.t("Open-Meteo respondió algo inesperado")) }
            })
        }
        x.open("GET", url); x.send()
        return { drop: () => { end(() => {}); x.abort() } }
    }
    Component { id: late; Timer { property var call; interval: 12000; running: true; onTriggered: call.abort() } }

    // --- one place or another, or none ----------------------------------------------------
    function _stop() { _call?.drop(); _call = null; busy = false; trouble = "" }
    function _anew() {
        _stop()
        if (data && (!ready || data.spot !== _spot)) { data = null; kept.setText("") }
        if (ready && !data) look(true)
    }
    property bool _up: false              // from here on, a change is a change and not the start
    Component.onCompleted: _up = true
    on_SpotChanged: if (_up) Qt.callLater(_anew)
    Connections { target: root.c; function onOnChanged() { Qt.callLater(root._anew) } }
    FileView {
        id: kept
        path: Paths.state + "/weather.json"
        printErrors: false; atomicWrites: true
        onLoaded: { if (root.data || !root.ready) return; try { const d = JSON.parse(text()); if (d.spot === root._spot) root.data = d } catch (e) {} }
    }

    // --- finding a place ---------------------------------------------------------------------
    property var places: []
    property bool seeking: false
    property string sought: ""            // what the list answers to
    property string lost: ""
    property var _hunt: null
    function find(text) {
        const t = text.trim()
        _hunt?.drop(); _hunt = null; seeking = false; lost = ""
        if (t.length < 2) { places = []; sought = ""; return }
        seeking = true
        _hunt = _get((base || "https://geocoding-api.open-meteo.com") + "/v1/search?count=6&format=json&language=" + Lang.code + "&name=" + encodeURIComponent(t), r => {
            root.seeking = false; root.sought = t
            // Two decimals are a kilometre: enough for the sky, and no more than that is told.
            root.places = (r.results ?? []).map(p => ({ name: p.name, region: [p.admin1, p.country].filter(x => x && x !== p.name).join(", "), lat: Math.round(p.latitude * 100) / 100, lon: Math.round(p.longitude * 100) / 100 }))
        }, why => { root.seeking = false; root.places = []; root.sought = ""; root.lost = why })
    }
    function settle(p) { places = []; sought = ""; c.place = p }
}
