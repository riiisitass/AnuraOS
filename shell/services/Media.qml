pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Reproductor activo (MPRIS): el que está sonando o, si no, el primero.
Singleton {
    id: root
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool active: player !== null
    readonly property string title: player ? (player.trackTitle || (player.isPlaying ? "Reproduciendo" : "En pausa")) : "Nada sonando"
    readonly property string artist: {
        if (!player) return "Abre música o un video para verlo aquí"
        const a = player.trackArtist || ""
        return a + (a && player.identity ? " · " : "") + (player.identity || "")
    }
    readonly property bool playing: player?.isPlaying ?? false
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0
    // «1:23» a partir de segundos
    function clock(sec) { sec = Math.max(0, Math.floor(sec)); return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0") }
    readonly property string times: player && player.length > 0 ? clock(player.position) + " / " + clock(player.length) : ""
    readonly property string art: player?.trackArtUrl || ""
    function toggle() { if (player?.canTogglePlaying) player.togglePlaying() }
    function next() { if (player?.canGoNext) player.next() }
    function previous() { if (player?.canGoPrevious) player.previous() }

    // la posición de MPRIS no emite cambios: se refresca mientras suena (más seguido si se muestran letras)
    Timer { interval: root.lyricsWanted ? 300 : 1000; repeat: true; running: root.playing; onTriggered: root.player?.positionChanged() }

    // ── Letras (LRCLIB, sincronizadas cuando las hay) ──
    // solo se buscan mientras algún widget las muestra; se pide por artista, título y duración
    property int lyricsUsers: 0
    readonly property bool lyricsWanted: lyricsUsers > 0
    property var lyrics: []          // [{ t: segundos, s: "línea" }] (t = -1 si no vienen sincronizadas)
    property string lyricsState: ""  // "" | buscando | ninguna | ok
    readonly property string trackKey: player ? (player.trackArtist || "") + "\u0001" + (player.trackTitle || "") : ""
    readonly property int lyricIndex: {
        if (!lyrics.length || lyrics[0].t < 0 || !player) return -1
        const pos = player.position + 0.25
        let i = -1
        for (let k = 0; k < lyrics.length; k++) { if (lyrics[k].t <= pos) i = k; else break }
        return i
    }
    function lyricAt(off) { const i = lyricIndex + off; return i >= 0 && i < lyrics.length ? lyrics[i].s : "" }
    onTrackKeyChanged: fetchLyrics()
    onLyricsWantedChanged: if (lyricsWanted && lyricsState === "") fetchLyrics()
    function fetchLyrics() {
        lyrics = []; lyricsState = ""
        if (!lyricsWanted || !player || !player.trackTitle) return
        lyricsState = "buscando"
        lrc.command = ["sh", "-c", 'curl -sfG --max-time 8 -A "RanitaxOS" https://lrclib.net/api/get --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" ' + (player.length > 0 ? '--data-urlencode "duration=$3"' : '') + ' || curl -sfG --max-time 8 -A "RanitaxOS" https://lrclib.net/api/search --data-urlencode "track_name=$2" --data-urlencode "artist_name=$1"',
                       "letra", player.trackArtist || "", player.trackTitle || "", String(Math.round(player.length || 0))]
        lrc.key = trackKey
        lrc.running = true
    }
    Process {
        id: lrc
        property string key
        stdout: StdioCollector {
            onStreamFinished: {
                if (lrc.key !== root.trackKey) return
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (Array.isArray(j)) j = j.find(x => x.syncedLyrics) ?? j[0] ?? null
                const out = []
                if (j && j.syncedLyrics) {
                    for (const l of j.syncedLyrics.split("\n")) {
                        const m = l.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/)
                        if (m && m[3].trim()) out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), s: m[3].trim() })
                    }
                } else if (j && j.plainLyrics) {
                    for (const l of j.plainLyrics.split("\n")) if (l.trim()) out.push({ t: -1, s: l.trim() })
                }
                root.lyrics = out
                root.lyricsState = out.length ? "ok" : "ninguna"
            }
        }
        onExited: code => { if (code !== 0 && lrc.key === root.trackKey) root.lyricsState = "ninguna" }
    }
}
