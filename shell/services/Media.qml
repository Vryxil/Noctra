pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.core

// MPRIS. Follows whatever is actually playing, unless a player is pinned.
Singleton {
    id: root
    readonly property var players: Mpris.players.values.filter(p => !p.dbusName.endsWith(".playerctld") && !idle(p))
    // Browsers stay on the bus long after the last tab went quiet: stopped, they offer nothing.
    // Other players keep their place while stopped if there is a track to go back to.
    function idle(p) { return p.playbackState === MprisPlaybackState.Stopped && (!p.trackTitle || !p.canPlay || /\.(brave|chromium|chrome|firefox|librewolf|zen|vivaldi|opera|edge|msedge)\b/i.test(p.dbusName)) }
    property var pinned: null
    readonly property var _memo: ({ last: null })     // plain object on purpose: remembering must not re-evaluate
    readonly property var player: {
        if (pinned && players.includes(pinned)) return pinned
        const playing = players.find(p => p.isPlaying)
        if (playing) return playing
        return players.includes(_memo.last) ? _memo.last : players[0] ?? null
    }
    onPlayerChanged: if (player) _memo.last = player
    readonly property bool present: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || (present ? Lang.t("Sin título") : "")
    readonly property string artist: player?.trackArtist || player?.trackAlbumArtist || ""
    readonly property string album: player?.trackAlbum ?? ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property real progress: length > 0 ? Math.min(1, player.position / length) : 0
    property int watchers: 0

    function clock(s) { s = Math.max(0, Math.floor(s || 0)); const h = Math.floor(s / 3600); return (h ? h + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") : Math.floor(s / 60)) + ":" + String(s % 60).padStart(2, "0") }
    function turn(by) {                               // hands the controls to the next source; nobody is paused or skipped
        if (players.length < 2) return
        pinned = players[(players.indexOf(player) + by + players.length) % players.length]; Sounds.play("interfaz")
    }
    function toggle() { if (player?.canTogglePlaying) player.togglePlaying() }
    function next() { if (player?.canGoNext) player.next() }
    function prev() { if (player?.canGoPrevious) player.previous() }
    function seek(f) { if (player?.canSeek && length > 0) player.position = f * length }
    function cycleLoop() {
        if (player?.loopSupported) player.loopState = player.loopState === MprisLoopState.None ? MprisLoopState.Playlist : player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
    // MPRIS does not push position; ask only while a progress bar is visible.
    Timer { running: root.watchers > 0 && root.playing; interval: 500; repeat: true; onTriggered: root.player?.positionChanged() }

    // Track changes can surface as a quiet notification.
    property string _track: ""
    onTitleChanged: announce.restart()
    Timer {
        id: announce; interval: 700
        onTriggered: {
            const t = root.title + root.artist
            if (t === root._track) return
            const first = root._track === ""
            root._track = t
            if (!first && root.playing && root.title && Config.notifications.nowPlaying && Shell.active !== "player")
                Notices.post({ summary: root.title, body: [root.artist, root.album].filter(x => x).join(" · "), image: root.art, glyph: "music", urgency: 0, category: "medios", app: root.player.identity, transient: true })
        }
    }
}
