import QtQuick
import Quickshell
import "../theme"
import "../services"

// Tarjeta del reproductor (Frames 9 y 10): carátula, título, artista,
// progreso opcional y controles anterior / reproducir / siguiente.
Rectangle {
    id: root
    property bool showProgress: false
    property int artSize: 56

    implicitHeight: artSize + Theme.space4 * 2
    radius: Theme.radiusLg
    color: Theme.surfaceHigh

    Rectangle {
        id: art
        x: Theme.space4
        anchors.verticalCenter: parent.verticalCenter
        width: root.artSize; height: root.artSize
        radius: Theme.radiusMd
        clip: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.accentPurple }
            GradientStop { position: 1.0; color: Theme.accentPurple }
        }
        Icon { anchors.centerIn: parent; themeName: "audio-x-generic-symbolic"; size: root.artSize * 0.4; color: "white"; visible: cover.status !== Image.Ready }
        Image {
            id: cover
            anchors.fill: parent
            source: Media.art
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(root.artSize * 2, root.artSize * 2)
            visible: cover.status === Image.Ready
        }
    }

    Column {
        anchors { left: art.right; leftMargin: Theme.space4; right: controls.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
        spacing: 3
        Txt { width: parent.width; text: Media.title; font.pixelSize: Theme.bodySize + (root.showProgress ? 4 : 1); font.weight: Font.DemiBold }
        Txt { width: parent.width; text: Media.artist; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        Rectangle {
            visible: root.showProgress
            width: parent.width; height: 4; radius: 2
            color: Theme.surfaceHigh
            Rectangle {
                width: parent.width * Media.progress; height: parent.height; radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
            }
        }
        Txt {
            visible: root.showProgress && Media.times !== ""
            width: parent.width
            text: Media.times
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1; font.features: { "tnum": 1 }
        }
    }

    // sin nada sonando: en vez de controles apagados, un acceso a la carpeta de música
    GlassButton {
        visible: !Media.active
        // mismo margen que la carátula a la izquierda (16 px)
        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
        height: 36
        text: "Mi música"
        // un clic cada 2 s: los clics seguidos ya no abren una ventana de Archivos por clic
        property double last: 0
        onClicked: { if (Date.now() - last < 2000) return; last = Date.now(); Quickshell.execDetached(["sh", "-c", 'exec xdg-open "$(xdg-user-dir MUSIC)"']) }
    }
    Row {
        id: controls
        visible: Media.active
        // los botones tienen 36 px de área y el ícono 16: se descuenta el aire interno para que el último
        // ícono quede a 16 px del borde, como la carátula
        anchors { right: parent.right; rightMargin: Math.max(0, Theme.space4 - (Theme.hitSize - 16) / 2); verticalCenter: parent.verticalCenter }
        IslandButton { onClicked: Media.previous(); Icon { themeName: "media-skip-backward-symbolic"; size: 16 } }
        IslandButton { onClicked: Media.toggle(); Icon { themeName: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; size: 18 } }
        IslandButton { onClicked: Media.next(); Icon { themeName: "media-skip-forward-symbolic"; size: 16 } }
    }
}
