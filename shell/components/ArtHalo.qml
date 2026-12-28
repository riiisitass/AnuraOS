import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import "../services"

// Los colores de la carátula difuminados detrás del contenido, recortados a las esquinas de la tarjeta.
// Se difumina una sola vez, en una lámina de 160×100, y esa lámina se agranda: verla no cuesta nada. Antes se
// agrandaba la carátula a 6×6 px y se notaban las manchas y los bordes de cada punto.
ClippingRectangle {
    id: root
    color: "transparent"
    visible: !!Media.art && img.status === Image.Ready
    property bool on: true
    Item {
        id: small
        width: 160; height: 100
        visible: false
        Image {
            id: img
            anchors.fill: parent
            source: root.on ? Media.art : ""
            sourceSize: Qt.size(40, 40)
            fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
            visible: false
            onStatusChanged: if (status === Image.Ready) Qt.callLater(sheet.scheduleUpdate)
        }
        MultiEffect {
            anchors.fill: parent
            source: img
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 48
            saturation: 0.15
        }
    }
    // sin el borde de la lámina, que al difuminarse queda transparente
    ShaderEffectSource {
        id: sheet
        anchors.fill: parent
        sourceItem: small
        sourceRect: Qt.rect(24, 15, 112, 70)
        textureSize: Qt.size(112, 70)
        live: false; smooth: true
    }
}
