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
    // un toque (12 %) del color de la carátula en el fondo, como en Apple Music: el texto mantiene su
    // contraste porque el tinte es leve. Sin carátula, el fondo de siempre.
    color: Theme.surfaceHigh
    // el fondo es translúcido: el tinte va en su propia capa, debajo del contenido
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        Behavior on color { ColorAnimation { duration: Motion.ambient } }
        opacity: cover.status === Image.Ready && quant.colors.length ? 0.12 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
    }
    // color con más carácter de la carátula: el más saturado entre los que no son casi negros ni casi blancos
    readonly property color tint: {
        const cs = quant.colors
        let best = Theme.accentPurple, score = -1
        for (let i = 0; i < cs.length; i++) {
            const c = cs[i], v = Math.max(c.r, c.g, c.b), sat = v > 0 ? (v - Math.min(c.r, c.g, c.b)) / v : 0
            if (v < 0.18 || (sat < 0.12 && v > 0.9)) continue
            if (sat * v > score) { score = sat * v; best = c }
        }
        return best
    }
    ColorQuantizer {
        id: quant
        // solo con la tarjeta a la vista y una carátula local (la cuantización se hace una vez por carátula)
        source: root.visible && cover.status === Image.Ready && /^(file:|\/)/.test(String(Media.art)) ? Media.art : ""
        depth: 3
        rescaleSize: 32
    }

    RoundCover {
        id: cover
        x: Theme.space4
        anchors.verticalCenter: parent.verticalCenter
        width: root.artSize; height: root.artSize
    }

    Column {
        anchors { left: cover.right; leftMargin: Theme.space4; right: controls.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
        spacing: 3
        // al cambiar de canción, el texto nuevo entra desde la derecha
        id: song
        property real slide: 0
        transform: Translate { x: song.slide }
        Connections { target: Media; function onTitleChanged() { if (root.visible) change.restart() } }
        ParallelAnimation {
            id: change
            NumberAnimation { target: song; property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
            NumberAnimation { target: song; property: "slide"; from: 14; to: 0; duration: Motion.ambient; easing.type: Motion.ambientEasing }
        }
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
        IslandButton { onClicked: Media.toggle(); Icon { id: play; onThemeNameChanged: if (root.visible) playHop.restart(); themeName: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; size: 18 } }
        Hop { id: playHop; target: play }
        IslandButton { onClicked: Media.next(); Icon { themeName: "media-skip-forward-symbolic"; size: 16 } }
    }
}
