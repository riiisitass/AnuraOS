import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Lo que suena, al tocar la música de la barra: carátula, controles completos y la letra que avanza con la
// canción. La tarjeta toma los colores de la carátula. Espacio pausa, ← → saltan 5 segundos.
PopoverCard {
    id: pop
    name: "music"
    centered: true
    cardWidth: 520

    property bool lyrics: false
    // la letra se busca solo si la pides
    property bool counted: false
    readonly property bool want: open && lyrics
    function sync() { if (want !== counted) { counted = want; Media.lyricsUsers += want ? 1 : -1 } }
    onWantChanged: sync()
    Component.onDestruction: if (counted) Media.lyricsUsers--

    onKeyPressed: e => {
        if (e.key === Qt.Key_Space) Media.toggle()
        else if (e.key === Qt.Key_Right) Media.seekSec(Math.min(Media.length - 1, Media.position + 5))
        else if (e.key === Qt.Key_Left) Media.seekSec(Math.max(0, Media.position - 5))
        else return
        e.accepted = true
    }

    backdrop: Item {
        ArtHalo { anchors.fill: parent; radius: Theme.radiusLg; on: pop.open || pop.visible; opacity: Theme.isDark ? 0.34 : 0.14 }
    }

    Row {
        width: parent.width
        spacing: Theme.space4
        RoundCover { id: cover; width: 136; height: 136 }
        Item {
            width: parent.width - cover.width - Theme.space4; height: cover.height
            Column {
                id: song
                width: parent.width; spacing: 2
                property real slide: 0
                transform: Translate { x: song.slide }
                Item {
                    width: parent.width; height: name.height
                    Txt { id: name; width: parent.width - (chip.visible ? chip.width + Theme.space2 : 0); text: Media.title; font.pixelSize: Theme.titleSize - 2; font.weight: Font.Bold; elide: Text.ElideRight }
                    // con más de un reproductor abierto, un clic pasa al siguiente
                    Rectangle {
                        id: chip
                        visible: sl.text !== ""
                        readonly property bool many: Media.players.length > 1
                        anchors { right: parent.right; verticalCenter: name.verticalCenter }
                        width: Math.min(140, sl.implicitWidth + Theme.space4); height: 24; radius: 12
                        color: many && ch.hovered ? Theme.tonalContainerHover : Theme.tonalContainer
                        Txt { id: sl; anchors.centerIn: parent; width: Math.min(implicitWidth, 124); elide: Text.ElideRight; color: Theme.inkOnTonal; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                              text: (Media.player?.identity ?? "") + (chip.many ? " ⇄" : "") }
                        HoverHandler { id: ch; enabled: chip.many; cursorShape: Qt.PointingHandCursor }
                        TapHandler { enabled: chip.many; onTapped: Media.cyclePlayer() }
                        KeyArea { enabled: chip.many; name: "Cambiar de reproductor"; onActivated: Media.cyclePlayer() }
                    }
                }
                Txt { width: parent.width; color: Theme.textSecondary; elide: Text.ElideRight
                      text: [Media.player?.trackArtist, Media.player?.trackAlbum].filter(x => x).join(" · ") || (Media.active ? "" : Media.artist) }
                Connections { target: Media; function onTitleChanged() { if (pop.shown) change.restart() } }
                ParallelAnimation {
                    id: change
                    NumberAnimation { target: song; property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                    NumberAnimation { target: song; property: "slide"; from: 14; to: 0; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                }
            }
            SeekBar { id: bar; y: 64; width: parent.width }
            Txt { y: 72; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                  visible: Media.length > 0; text: Media.clock(bar.dragging ? bar.dragFrac * Media.length : Media.position) }
            Txt { y: 72; anchors.right: parent.right; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                  visible: Media.length > 0; text: "−" + Media.clock(Media.length * (1 - bar.shown)) }
            MediaControls { anchors { bottom: parent.bottom; left: parent.left; leftMargin: -8 } mainSize: 44 }
            GlassButton { anchors { bottom: parent.bottom; bottomMargin: 4; right: parent.right } horizontalPadding: Theme.space3
                          visible: Media.active; text: "Letra"; accent: pop.lyrics; onClicked: pop.lyrics = !pop.lyrics }
        }
    }

    Item {
        visible: pop.lyrics
        width: parent.width; height: Media.lyricsState === "ok" ? 176 : 56
        LyricsList { anchors.fill: parent; visible: Media.lyricsState === "ok"; nowSize: Theme.bodySize + 4 }
        Row {
            anchors.centerIn: parent; spacing: Theme.space2
            visible: Media.lyricsState !== "ok"
            Spinner { anchors.verticalCenter: parent.verticalCenter; visible: Media.lyricsState === "buscando" }
            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; color: Theme.textSecondary
                  text: Media.lyricsState === "buscando" ? "Buscando la letra…" : "La letra de esta canción no está disponible" }
        }
    }
}
