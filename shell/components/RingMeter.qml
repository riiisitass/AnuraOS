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
    property real line: 2.5
    width: size; height: size

    Canvas {
        id: cv
        anchors.fill: parent
        // sin animación y en pasos de 2 %: animar el aro cada 2 s mantenía vivo el reloj de animaciones,
        // y con él Qt repintaba todas las capas del shell (y Hyprland recalculaba el blur bajo cada ventana)
        property real v: Math.round(Math.max(0, Math.min(1, ring.value)) * 50) / 50
        property color c: ring.tint
        onVChanged: requestPaint()
        onCChanged: requestPaint()
        readonly property bool dark: Theme.isDark
        onDarkChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d"), r = width / 2 - ring.line / 2 - 0.25
            ctx.reset()
            ctx.lineWidth = ring.line; ctx.lineCap = "round"
            ctx.strokeStyle = Theme.isDark ? Qt.rgba(1, 1, 1, 0.16) : Theme.inkA(0.12)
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
