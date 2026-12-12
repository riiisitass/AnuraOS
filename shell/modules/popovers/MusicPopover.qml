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

    function fmt(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2) }

    Row {
        width: parent.width
        spacing: Theme.space4
        Rectangle {
            width: 120; height: 120; radius: Theme.radiusMd
            clip: true
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accentCyan }
                GradientStop { position: 1.0; color: Theme.accentPurple }
            }
            Image { anchors.fill: parent; source: Media.art; sourceSize: Qt.size(240, 240); fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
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
                Txt { anchors.verticalCenter: parent.verticalCenter; width: 32; text: pop.fmt(Media.player?.position ?? 0); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80; height: 4; radius: 2
                    color: Theme.borderSpecular
                    Rectangle { width: parent.width * Media.progress; height: parent.height; radius: 2; color: Theme.textPrimary }
                    Rectangle { x: parent.width * Media.progress - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: Theme.textPrimary }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -8
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => { const p = Media.player; if (p?.canSeek && p.length > 0) p.position = p.length * Math.max(0, Math.min(1, (m.x - 8) / (width - 16))) }
                    }
                }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: 32; text: pop.fmt(Media.player?.length ?? 0); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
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
