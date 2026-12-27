import QtQuick
import Quickshell.Services.Mpris
import "../theme"
import "../services"

// Controles completos de lo que suena: mezclar, anterior, reproducir, siguiente y repetir. Los que el
// reproductor no ofrece no aparecen. Se llega con Tab y dicen su nombre al lector de pantalla.
Row {
    id: root
    property int size: 36
    property int mainSize: size
    property int glyph: 18
    spacing: Theme.space2

    component Round: Rectangle {
        id: rb
        property string icon
        property string label
        property bool main: false
        property bool lit: false           // encendido: fondo tonal además del color
        property bool able: true
        signal tapped()
        anchors.verticalCenter: parent.verticalCenter
        width: main ? root.mainSize : root.size; height: width; radius: width / 2
        opacity: able ? 1 : 0.35
        color: main ? (Theme.isDark ? Theme.textPrimary : Theme.accentSolid) : lit ? Theme.tonalContainer : rh.hovered && able ? Theme.hoverTint : "transparent"
        scale: rt.pressed && able ? 0.92 : 1
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Icon {
            anchors.centerIn: parent; themeName: rb.icon; tinted: rb.main || rb.lit
            size: rb.main ? root.glyph + 2 : rb.lit || rb.icon.indexOf("playlist") > 0 ? root.glyph - 2 : root.glyph
            color: rb.main ? (Theme.isDark ? Theme.ink : "white") : rb.lit ? Theme.inkOnTonal : Theme.textPrimary
        }
        HoverHandler { id: rh; enabled: rb.able; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: rt; enabled: rb.able; onTapped: rb.tapped() }
        KeyArea { enabled: rb.able; name: rb.label; onActivated: rb.tapped() }
    }
    readonly property var p: Media.player
    readonly property int loop: p?.loopState ?? MprisLoopState.None

    Round { visible: root.p?.shuffleSupported ?? false; icon: "media-playlist-shuffle-symbolic"; label: lit ? "Dejar de mezclar" : "Mezclar"; lit: root.p?.shuffle ?? false; onTapped: Media.toggleShuffle() }
    Round { icon: "media-skip-backward-symbolic"; label: "Anterior"; able: root.p?.canGoPrevious ?? false; onTapped: Media.previous() }
    Round { main: true; icon: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; label: Media.playing ? "Pausar" : "Reproducir"; onTapped: Media.toggle() }
    Round { icon: "media-skip-forward-symbolic"; label: "Siguiente"; able: root.p?.canGoNext ?? false; onTapped: Media.next() }
    Round {
        visible: root.p?.loopSupported ?? false
        icon: root.loop === MprisLoopState.Track ? "media-playlist-repeat-song-symbolic" : "media-playlist-repeat-symbolic"
        label: root.loop === MprisLoopState.None ? "Repetir la lista" : root.loop === MprisLoopState.Playlist ? "Repetir esta canción" : "Dejar de repetir"
        lit: root.loop !== MprisLoopState.None
        onTapped: Media.cycleLoop()
    }
}
