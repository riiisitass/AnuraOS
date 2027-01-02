import QtQuick
import "../theme"
import "../services"

// Rueda de carga liviana en Canvas (sin QtQuick.Shapes), respeta Prefs.calm.
Item {
    id: root
    property real size: 18
    property color color: Theme.accent
    property real strokeWidth: 2
    implicitWidth: size; implicitHeight: size

    Canvas {
        id: cv
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const r = Math.max(2, Math.min(width, height) / 2 - root.strokeWidth)
            const cx = width / 2, cy = height / 2
            c.lineWidth = root.strokeWidth
            c.lineCap = "round"
            c.strokeStyle = Qt.alpha(root.color, 0.22)
            c.beginPath()
            c.arc(cx, cy, r, 0, Math.PI * 2)
            c.stroke()
            c.strokeStyle = root.color
            c.beginPath()
            c.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 0.65)
            c.stroke()
        }
        Connections { target: root; function onColorChanged() { cv.requestPaint() } }
        RotationAnimation on rotation {
            running: root.visible && !Prefs.calm
            from: 0; to: 360
            duration: Motion.spin
            loops: Animation.Infinite
        }
    }
}
