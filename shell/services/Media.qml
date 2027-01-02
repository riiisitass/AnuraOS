pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../theme"

// Reproductor activo (MPRIS): el que está sonando o, si no, el primero.
Singleton {
    id: root
    readonly property var players: Mpris.players.values
    // Reproductor elegido, «pegajoso»: no se cambia en cuanto otro empieza a sonar. Los navegadores pausan
    // un instante al saltar en la barra de tiempo, y con eso el shell se pasaba a otra pestaña (un anuncio
    // de 30 s, otro video): la barra mostraba esa duración y el salto caía en el reproductor equivocado.
    // Solo se cambia si el elegido desapareció, o si otro lleva sonando más de 2 s mientras este no.
    property var chosen: null
    readonly property var player: (chosen && players.indexOf(chosen) >= 0) ? chosen
                                  : (players.find(p => p.isPlaying) ?? players[0] ?? null)
    property var rival: null
    property int rivalTicks: 0
    Timer {
        interval: 1000; repeat: true; running: root.players.length > 1     // con uno solo no hay entre cuáles elegir
        onTriggered: {
            const cur = root.chosen && root.players.indexOf(root.chosen) >= 0 ? root.chosen : null
            if (!cur) { root.chosen = root.players.find(p => p.isPlaying) ?? null; root.rivalTicks = 0; return }
            const other = root.players.find(p => p !== cur && p.isPlaying)
            if (!other || other !== root.passed) root.passed = null
            if (!other || cur.isPlaying || other === root.passed) { root.rival = null; root.rivalTicks = 0; return }
            if (other !== root.rival) { root.rival = other; root.rivalTicks = 0 }
            if (++root.rivalTicks >= 2) { root.chosen = other; root.rival = null; root.rivalTicks = 0 }
        }
    }
    // cambio a mano (chip con el nombre de la app): el que se dejó atrás no vuelve solo aunque siga sonando
    property var passed: null
    function cyclePlayer() {
        if (players.length < 2) return
        const old = player
        chosen = players[(players.indexOf(old) + 1) % players.length]
        passed = old; rival = null; rivalTicks = 0; holdAt = -1
    }
    function toggleShuffle() { const p = player; if (p?.shuffleSupported && p.canControl) { pin(); p.shuffle = !p.shuffle } }
    // repetir: no → toda la lista → esta canción
    function cycleLoop() {
        const p = player
        if (!p?.loopSupported || !p.canControl) return
        pin()
        p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
    // salto a un segundo exacto (clic en un verso de la letra)
    function seekSec(t) { if (length > 0 && t >= 0) seekTo(t / length) }
    // al dar play/pausa o saltar desde el shell, ese reproductor pasa a ser el elegido
    function pin() { if (player) chosen = player }
    // salto a una fracción de la canción (posición absoluta). Mientras el navegador carga esa parte,
    // Firefox/LibreWolf informa la posición 0: la barra parecía «reiniciarse». Por eso se sostiene el
    // punto elegido hasta que el reproductor llega ahí (o pasan 10 s).
    property real holdAt: -1
    function seekTo(frac) {
        const p = player
        if (!p || !p.canSeek || !(length > 0)) return
        pin()
        const target = length * Math.max(0, Math.min(1, frac))
        p.position = target
        holdAt = target
        holdEnd.restart()
    }
    Timer { id: holdEnd; interval: 10000; onTriggered: root.holdAt = -1 }
    Timer {     // suelta el punto sostenido apenas el reproductor informa una posición cercana
        interval: 500; repeat: true; running: root.holdAt >= 0
        onTriggered: { const p = root.player; if (!p) { root.holdAt = -1; return } p.positionChanged(); if (Math.abs(p.position - root.holdAt) < 4) root.holdAt = -1 }
    }
    readonly property real position: holdAt >= 0 ? holdAt : (player?.position ?? 0)
    readonly property bool active: player !== null
    // ¿es música? Los navegadores también anuncian videos, y la isla se abría con cualquiera de YouTube. Un video no trae
    // álbum; una canción sí, o viene de un sitio de música o de un canal de artista
    readonly property bool isSong: {
        const p = player
        if (!p) return false
        if (p.trackAlbum || /( - Topic|VEVO)$/i.test(p.trackArtist || "")) return true
        if (/(music\.youtube|open\.spotify|soundcloud|deezer|tidal|bandcamp|music\.apple|music\.amazon)\./i.test(((p.metadata || {})["xesam:url"] || "") + ".")) return true
        return !/firefox|mozilla|librewolf|chrom|brave|vivaldi|edge|opera|zen|floorp|mpv|vlc|celluloid|totem|showtime|haruna/i.test((p.identity || "") + " " + (p.desktopEntry || ""))
    }
    readonly property string title: player ? (player.trackTitle || (player.isPlaying ? "Reproduciendo" : "En pausa")) : "Sin reproducción"
    readonly property string artist: {
        if (!player) return "Reproduce música o un video"
        const a = player.trackArtist || ""
        return a + (a && player.identity ? " · " : "") + (player.identity || "")
    }
    readonly property bool playing: player?.isPlaying ?? false
    // Duración estable: YouTube en Firefox/LibreWolf alterna la pista real con otra de ~30 s ya «terminada»
    // (anuncio o vista previa) bajo el mismo título; la barra saltaba a «30 s y al final». Para la misma
    // pista se usa la duración más larga vista.
    property string lenKey: ""
    property real lenMax: 0
    readonly property real length: {
        const p = player
        if (!p || !(p.length > 0)) return 0
        return trackKey === lenKey ? Math.max(lenMax, p.length) : p.length
    }
    Connections {
        target: root.player
        function onLengthChanged() { root.noteLength() }
    }
    function noteLength() {
        const p = player
        if (!p) return
        if (trackKey !== lenKey) { lenKey = trackKey; lenMax = p.length > 0 ? p.length : 0 }
        else if (p.length > lenMax) lenMax = p.length
    }
    readonly property real progress: player && length > 0 ? Math.min(1, position / length) : 0
    // «1:23» a partir de segundos
    function clock(sec) { sec = Math.max(0, Math.floor(sec)); return Math.floor(sec / 60) + ":" + String(sec % 60).padStart(2, "0") }
    readonly property string times: player && length > 0 ? clock(position) + " / " + clock(length) : ""
    readonly property string art: player?.trackArtUrl || ""
    // tono de la carátula (llevado al acento aprobado más cercano): tiñe el ecualizador de la isla
    property color artTone: Theme.accentPurple
    // la ruta real de una carátula local: en la URL los espacios y las tildes van como %20, %C3%A1…
    function _artPath(u) { if (!u.startsWith("file://")) return u; try { return decodeURIComponent(u.slice(7)) } catch (e) { return u.slice(7) } }
    onArtChanged: {
        artToneProc.running = false
        if (!art) { artTone = Theme.accentPurple; return }
        artToneProc.command = ["sh", "-c", 'f="$1"; t="${XDG_RUNTIME_DIR:-/tmp}/anura-arte"; case "$f" in http*) curl -sfL --max-time 4 -o "$t" "$f" && f="$t" || exit;; esac; python3 -c "$2" "$f" "$3"',
                               "sh", _artPath(art), Wallpaper.toneScript, Theme.accents.join(",")]
        artToneProc.running = true
    }
    Process {
        id: artToneProc
        stdout: StdioCollector {
            onStreamFinished: { const c = this.text.trim(); if (/^#[0-9A-Fa-f]{6}$/.test(c) && c.toUpperCase() !== "#9CA3AF") root.artTone = c }
        }
    }
    function toggle() { if (player?.canTogglePlaying) { pin(); player.togglePlaying() } }
    function next() { if (player?.canGoNext) { pin(); player.next() } }
    function previous() { if (player?.canGoPrevious) { pin(); player.previous() } }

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
        const pos = position + 0.25
        let i = -1
        for (let k = 0; k < lyrics.length; k++) { if (lyrics[k].t <= pos) i = k; else break }
        return i
    }
    function lyricAt(off) { const i = lyricIndex + off; return i >= 0 && i < lyrics.length ? lyrics[i].s : "" }
    onTrackKeyChanged: { noteLength(); fetchLyrics() }
    onLyricsWantedChanged: if (lyricsWanted && lyricsState === "") fetchLyrics()
    function fetchLyrics() {
        lyrics = []; lyricsState = ""
        if (!lyricsWanted || !player || !player.trackTitle) return
        lyricsState = "buscando"
        if (lrc.running) { lrc.again = true; return }      // aún busca la canción anterior: al terminar se busca esta
        // varios artistas («A, B y C») o adornos del título («(Video Oficial)», «ft. …») no calzan con LRCLIB
        const who = (player.trackArtist || "").split(/\s*(?:,|;|&|\bfeat\.?|\bft\.?|\s+y\s+|\s+x\s+)\s*/i)[0].replace(/\s*-\s*Topic$/i, "").replace(/VEVO$/, "").trim()
        let song = player.trackTitle.replace(/\s*[\(\[][^\)\]]*(?:official|oficial|video|audio|lyric|letra|visuali[sz]er|feat|ft\.|remaster|prod)[^\)\]]*[\)\]]/gi, "").replace(/\s+(?:feat|ft)\.?\s.*$/i, "").trim()
        if (who && song.toLowerCase().startsWith(who.toLowerCase() + " - ")) song = song.slice(who.length + 3).trim()
        // varias fuentes, de la más precisa a la más amplia: LRCLIB exacto (con duración), LRCLIB por artista y título,
        // LRCLIB por texto libre y, si nada de eso tiene letra, lyrics.ovh (sin tiempos)
        lrc.command = ["sh", "-c", `
ok() { [ -n "$r" ] && [ "$r" != "[]" ] && [ "$r" != "null" ]; }
q() { curl -sfG --max-time 6 -A "AnuraOS" "$@"; }
L=https://lrclib.net/api
r=$(q $L/get --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" \${3:+--data-urlencode "duration=$3"}); ok && { echo "$r"; exit; }
r=$(q $L/search --data-urlencode "track_name=$4" --data-urlencode "artist_name=$5"); ok && { echo "$r"; exit; }
r=$(q $L/search --data-urlencode "q=$5 $4"); ok && { echo "$r"; exit; }
e() { printf %s "$1" | jq -sRr @uri; }
r=$(curl -sf --max-time 6 -A "AnuraOS" "https://api.lyrics.ovh/v1/$(e "$5")/$(e "$4")"); ok && echo "$r"`,
                       "letra", player.trackArtist || "", player.trackTitle || "", player.length > 0 ? String(Math.round(player.length)) : "", song || player.trackTitle, who || player.trackArtist || ""]
        lrc.key = trackKey
        lrc.running = true
    }
    Process {
        id: lrc
        property string key
        property bool again: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (lrc.key !== root.trackKey) return
                let j = null
                try { j = JSON.parse(text) } catch (e) { /* sin letra: se muestra «ninguna» */ }
                if (Array.isArray(j)) {
                    // la versión con duración más parecida, y mejor si viene sincronizada
                    const len = root.length, far = x => len > 0 && x.duration > 0 ? Math.abs(x.duration - len) : 0
                    j = j.filter(x => x.syncedLyrics || x.plainLyrics).sort((a, b) => (a.syncedLyrics ? 0 : 1) - (b.syncedLyrics ? 0 : 1) || far(a) - far(b))[0] ?? null
                }
                const out = []
                if (j && j.syncedLyrics) {
                    for (const l of j.syncedLyrics.split("\n")) {
                        const m = l.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/)
                        if (m && m[3].trim()) out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), s: m[3].trim() })
                    }
                } else if (j && j.plainLyrics) {
                    for (const l of j.plainLyrics.split("\n")) if (l.trim()) out.push({ t: -1, s: l.trim() })
                } else if (j && typeof j.lyrics === "string") {        // lyrics.ovh
                    for (const l of j.lyrics.replace(/\r/g, "").split("\n")) if (l.trim()) out.push({ t: -1, s: l.trim() })
                }
                root.lyrics = out
                root.lyricsState = out.length ? "ok" : "ninguna"
            }
        }
        onExited: code => { if (lrc.again) { lrc.again = false; root.fetchLyrics() } else if (code !== 0 && lrc.key === root.trackKey) root.lyricsState = "ninguna" }
    }
}
