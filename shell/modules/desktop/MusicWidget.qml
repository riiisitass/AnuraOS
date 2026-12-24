import QtQuick
import Quickshell.Services.Mpris
import "../../theme"
import "../../components"
import "../../services"

// Contenido del widget de Música: «Tarjeta», «Portada» o «Letras».
Item {
    id: root
    required property var win
    readonly property bool cover: win.cover
    readonly property bool lyricsView: win.lyricsView
    readonly property bool hot: win.cardHovered || bar1.dragging || bar2.dragging
    // «1:02 · −1:54» al pasar el puntero; mientras se arrastra la barra, el punto elegido
    function times(bar) {
        const p = bar.dragging ? bar.dragFrac * Media.length : Media.position
        return Media.clock(p) + " · −" + Media.clock(Media.length - p)
    }

    component Round: Rectangle {
        id: rb
        property string icon
        property bool main: false
        property bool lit: false
        property bool quiet: false         // discreto hasta que pasas el puntero
        property int glyph: 16
        opacity: quiet && !rh.hovered ? 0.7 : 1
        signal tapped()
        width: 28; height: width; radius: width / 2
        color: main ? (Theme.isDark ? Theme.textPrimary : Theme.accentSolid) : rh.hovered ? Theme.hoverTint : "transparent"
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Icon { anchors.centerIn: parent; themeName: rb.icon; size: rb.glyph; tinted: rb.lit
               color: rb.main ? (Theme.isDark ? Theme.ink : "white") : rb.lit ? Theme.accentPurple : Theme.textPrimary }
        HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: rb.tapped() }
    }
    // «Spotify ⇄»: con más de un reproductor abierto, un clic pasa al siguiente
    component PlayerChip: Rectangle {
        visible: Media.players.length > 1
        width: visible ? pc.implicitWidth + 14 : 0; height: 18; radius: 9
        color: ph.hovered ? Theme.pressTint : Theme.surfaceHighest
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Txt { id: pc; anchors.centerIn: parent; width: implicitWidth; text: (Media.player?.identity ?? "") + " ⇄"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.Medium }
        HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Media.cyclePlayer() }
    }

    MediaCard { visible: !root.cover && !root.lyricsView; anchors.centerIn: parent; width: parent.width + Theme.space6 * 2 - 2; artSize: 56; color: "transparent"; border.width: 0 }

    // ── «Letras» ── cabecera con carátula chica y, debajo, la letra que avanza con la canción
    Item {
        visible: root.lyricsView
        width: parent.width; height: parent.height
        // mientras está a la vista pide las letras (y la posición más seguido)
        property bool counted: false
        readonly property bool want: root.lyricsView && root.win.onTop
        function sync() { if (want !== counted) { counted = want; Media.lyricsUsers += want ? 1 : -1 } }
        onWantChanged: sync()
        Component.onCompleted: sync()
        Component.onDestruction: if (counted) Media.lyricsUsers--
        Item {
            id: lyHead
            width: parent.width; height: 48
            RoundCover {
                id: art1
                width: 48; height: 48; radius: Theme.radiusSm; iconSize: 22
                // un clic en la carátula pasa a «Portada»
                Rectangle { anchors.fill: parent; radius: Theme.radiusSm; color: Qt.rgba(0, 0, 0, 0.5); visible: ah.hovered
                    Icon { anchors.centerIn: parent; themeName: "view-fullscreen-symbolic"; size: 18; color: "white" } }
                HoverHandler { id: ah; enabled: Media.active; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: Media.active; onTapped: Desk.setOpt("music", "style", "portada") }
            }
            Column {
                anchors { left: art1.right; leftMargin: Theme.space3; right: ctl.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                spacing: 1
                Txt { font.family: root.win.ff; width: parent.width; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Txt { font.family: root.win.ff; width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                      visible: !chip1.visible
                      text: root.hot && Media.active && Media.length > 0 ? root.times(bar1) : Media.artist }
                PlayerChip { id: chip1; visible: Media.players.length > 1 && root.hot && !bar1.dragging }
            }
            Row {
                id: ctl
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2
                Round { anchors.verticalCenter: parent.verticalCenter; width: 26; quiet: true; visible: Media.player?.canGoPrevious ?? false; icon: "media-skip-backward-symbolic"; onTapped: Media.previous() }
                Round { main: true; width: 36; icon: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; onTapped: Media.toggle() }
                Round { anchors.verticalCenter: parent.verticalCenter; width: 26; quiet: true; visible: Media.player?.canGoNext ?? false; icon: "media-skip-forward-symbolic"; onTapped: Media.next() }
            }
        }
        LyricsList {
            anchors { top: lyHead.bottom; topMargin: Theme.space3; left: parent.left; right: parent.right; bottom: bar1.top; bottomMargin: Theme.space3 }
            visible: height > 20
            family: root.win.ff
        }
        SeekBar { id: bar1; visible: Media.active; anchors.bottom: parent.bottom; width: parent.width }
    }

    // ── «Portada» ── la carátula ocupa casi toda la tarjeta, con título y controles abajo
    Column {
        visible: root.cover
        width: parent.width; spacing: Theme.space2
        RoundCover {
            width: parent.width; height: width; radius: Theme.radiusMd; iconSize: 72
            // barras que «bailan» mientras suena
            Row {
                visible: Media.playing && !SystemStatus.gameMode
                anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                spacing: 3
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 4; radius: 2; color: "white"
                        height: 14 - index % 3 * 4
                        SequentialAnimation on height {
                            running: root.cover && root.win.onTop && Media.playing && !SystemStatus.gameMode && !Fusion.lowPower; loops: Animation.Infinite
                            NumberAnimation { to: 16 - index * 2; duration: Motion.release + index * 70; easing.type: Easing.InOutQuad }
                            NumberAnimation { to: 5; duration: Motion.release + index * 70; easing.type: Easing.InOutQuad }
                        }
                    }
                }
            }
            PlayerChip { anchors { left: parent.left; top: parent.top; margins: Theme.space2 } color: Theme.menuSmoke }
            // vuelta a «Letras» con un clic
            Rectangle {
                visible: root.hot
                anchors { right: parent.right; top: parent.top; margins: Theme.space2 }
                width: lt.implicitWidth + 20; height: 26; radius: 13; color: Theme.menuSmoke
                Txt { id: lt; anchors.centerIn: parent; width: implicitWidth; text: "Letra"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Desk.setOpt("music", "style", "letras") }
            }
        }
        Txt { font.family: root.win.ff; width: parent.width; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
        Txt { font.family: root.win.ff; width: parent.width; color: Theme.textSecondary; elide: Text.ElideRight
              text: root.hot && Media.active && Media.length > 0 ? root.times(bar2) : Media.artist }
        SeekBar { id: bar2; width: parent.width }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
            Round { width: 36; visible: Media.player?.shuffleSupported ?? false; icon: "media-playlist-shuffle-symbolic"; lit: Media.player?.shuffle ?? false; onTapped: Media.toggleShuffle() }
            Round { width: 36; glyph: 18; icon: "media-skip-backward-symbolic"; onTapped: Media.previous() }
            Round { width: 36; glyph: 18; main: true; icon: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; onTapped: Media.toggle() }
            Round { width: 36; glyph: 18; icon: "media-skip-forward-symbolic"; onTapped: Media.next() }
            Round { width: 36; visible: Media.player?.loopSupported ?? false
                    icon: Media.player?.loopState === MprisLoopState.Track ? "media-playlist-repeat-song-symbolic" : "media-playlist-repeat-symbolic"
                    lit: Media.player !== null && Media.player.loopState !== MprisLoopState.None; onTapped: Media.cycleLoop() }
        }
    }
}
