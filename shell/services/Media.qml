pragma Singleton
import QtQuick
import Quickshell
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

    // la posición de MPRIS no emite cambios: se refresca mientras suena
    Timer { interval: 1000; repeat: true; running: root.playing; onTriggered: root.player?.positionChanged() }
}
