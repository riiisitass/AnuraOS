import QtQuick
import "../theme"

// Aro de medición chico (uso de CPU, temperatura): un arco sobre un aro tenue, con el valor al centro.
// Canvas, no QtQuick.Shapes, para que vaya liviano en llvmpipe.
Item {
    id: ring
    property real value: 0          // 0..1
    property string label: ""
    property color tint: Theme.success
    property int size: 24
    width: size; height: size

    Canvas {
        id: cv
        anchors.fill: parent
        property real v: Math.max(0, Math.min(1, ring.value))
        property color c: ring.tint
        Behavior on v { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        onVChanged: requestPaint()
        onCChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d"), r = width / 2 - 1.5
            ctx.reset()
            ctx.lineWidth = 2.5; ctx.lineCap = "round"
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.16)
            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2); ctx.stroke()
            if (v > 0.005) {
                ctx.strokeStyle = c
                ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v); ctx.stroke()
            }
        }
    }
    Txt {
        anchors.centerIn: parent
        width: ring.size - 4
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: ring.label
        font.pixelSize: 9; font.weight: Font.Bold
        elide: Text.ElideRight
    }
}
