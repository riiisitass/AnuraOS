import QtQuick
import Quickshell.Widgets
import "../services"

// Los colores de la carátula difuminados detrás del contenido: la imagen a 6×6 px agrandada ya se ve
// difusa, sin efectos de GPU. Recortada a las esquinas de la tarjeta.
ClippingRectangle {
    id: root
    color: "transparent"
    visible: !!Media.art && img.status === Image.Ready
    property bool on: true
    Image {
        id: img
        anchors.fill: parent
        source: root.on ? Media.art : ""
        sourceSize: Qt.size(6, 6)
        fillMode: Image.Stretch; smooth: true; asynchronous: true
    }
}
