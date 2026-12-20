import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Isla Dinámica expandida con música (Figma Frame 19B): carátula grande,
// título, fuente, barra de progreso con tiempos y controles.
PopoverCard {
    id: pop
    name: "music"
    centered: true
    cardWidth: 520

    // ancho de los tiempos según la duración («3:45» o «244:57»), para que nunca se corten
    readonly property int timeW: Media.length >= 6000 ? 48 : Media.length >= 600 ? 40 : 32
    function fmt(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2) }

    Row {
        width: parent.width
        spacing: Theme.space4
        Rectangle {
            width: 120; height: 120; radius: Theme.radiusMd
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accentPurple }
                GradientStop { position: 1.0; color: Theme.accentPurple }
            }
            Image { id: popArt; anchors.fill: parent; source: Media.art; sourceSize: Qt.size(240, 240); fillMode: Image.PreserveAspectCrop; visible: popArt.status === Image.Ready }
        }
        Column {
            width: parent.width - 120 - Theme.space4
            spacing: Theme.space2
            Row {
                width: parent.width
                Txt { width: parent.width - src.width; text: Media.title; font.pixelSize: Theme.titleSize - 2; font.weight: Font.Bold; elide: Text.ElideRight }
                Rectangle {
                    id: src
                    visible: (Media.player?.identity ?? "") !== ""
                    width: sl.implicitWidth + Theme.space4; height: 24; radius: 12
                    color: Qt.alpha(Theme.accentPurple, 0.35)
                    Txt { id: sl; anchors.centerIn: parent; width: implicitWidth; text: Media.player?.identity ?? ""; font.pixelSize: Theme.labelSize }
                }
            }
            Txt { width: parent.width; text: Media.player?.trackArtist ?? ""; color: Theme.textSecondary; elide: Text.ElideRight }
            Row {
                width: parent.width
                spacing: Theme.space2
                Txt { anchors.verticalCenter: parent.verticalCenter; width: pop.timeW; horizontalAlignment: Text.AlignHCenter; text: pop.fmt(track.dragFrac >= 0 ? track.dragFrac * Media.length : Media.position); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - pop.timeW * 2 - Theme.space2 * 2; height: 4; radius: 2
                    color: Theme.borderSpecular
                    id: track
                    // mientras se arrastra, la barra sigue al puntero; al soltar se salta ahí
                    property real dragFrac: -1
                    readonly property real shown: dragFrac >= 0 ? dragFrac : Media.progress
                    Rectangle { width: parent.width * track.shown; height: parent.height; radius: 2; color: Theme.textPrimary }
                    Rectangle { x: parent.width * track.shown - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: Theme.textPrimary }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -8
                        enabled: Media.player?.canSeek ?? false
                        cursorShape: Qt.PointingHandCursor
                        function frac(m) { return Math.max(0, Math.min(1, (m.x - 8) / (width - 16))) }
                        onPressed: m => track.dragFrac = frac(m)
                        onPositionChanged: m => { if (pressed) track.dragFrac = frac(m) }
                        onReleased: m => { Media.seekTo(frac(m)); track.dragFrac = -1 }
                        onCanceled: track.dragFrac = -1
                    }
                }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: pop.timeW; horizontalAlignment: Text.AlignHCenter; text: pop.fmt(Media.length); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space4
                IslandButton { anchors.verticalCenter: parent.verticalCenter; onClicked: Media.previous(); Icon { themeName: "media-skip-backward-symbolic"; size: 16 } }
                Rectangle {
                    width: 44; height: 44; radius: 22
                    color: Theme.textPrimary
                    readonly property color glyph: Theme.isDark ? Qt.rgba(0, 0, 0, 0.85) : "white"
                    Row {   // pausa: dos barras
                        visible: Media.playing
                        anchors.centerIn: parent
                        spacing: 4
                        Rectangle { width: 4; height: 16; radius: 2; color: parent.parent.glyph }
                        Rectangle { width: 4; height: 16; radius: 2; color: parent.parent.glyph }
                    }
                    Txt { visible: !Media.playing; anchors.centerIn: parent; anchors.horizontalCenterOffset: 2; width: implicitWidth; text: "▶"; font.pixelSize: 18; color: parent.glyph }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
                }
                IslandButton { anchors.verticalCenter: parent.verticalCenter; onClicked: Media.next(); Icon { themeName: "media-skip-forward-symbolic"; size: 16 } }
            }
        }
    }
}
