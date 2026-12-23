import QtQuick
import Quickshell.Widgets
import "../theme"
import "../services"

// Carátula de lo que suena, con esquinas redondas de verdad. Se dibuja al doble y se reduce: así el
// borde queda suave también dentro de un widget agrandado. Sin carátula: una nota sobre cristal teñido.
Item {
    id: root
    property real radius: Theme.radiusMd
    property int iconSize: Math.round(width * 0.4)
    readonly property bool ready: img.status === Image.Ready
    readonly property alias status: img.status

    ClippingRectangle {
        width: root.width * 2; height: root.height * 2
        radius: root.radius * 2
        scale: 0.5; transformOrigin: Item.TopLeft
        color: root.ready ? "transparent" : Theme.tonalContainer
        Image {
            id: img
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(Math.ceil(root.width * 2), Math.ceil(root.height * 2))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; smooth: true
        }
    }
    Icon { visible: !root.ready; anchors.centerIn: parent; themeName: "audio-x-generic-symbolic"; size: root.iconSize; color: Theme.inkOnTonal }
}
