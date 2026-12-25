import QtQuick
import QtQuick.Shapes
import "../theme"

// Rueda de «trabajando»: un arco del acento que gira. Solo se anima mientras se ve.
Item {
    id: root
    property real size: 16
    property color color: Theme.accentPurple
    implicitWidth: size; implicitHeight: size
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.alpha(root.color, 0.25); strokeWidth: 2; fillColor: "transparent"
            PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.size / 2 - 1; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: root.color; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.size / 2 - 1; radiusY: radiusX; startAngle: -90; sweepAngle: 100 }
        }
        RotationAnimation on rotation { running: root.visible; from: 0; to: 360; duration: Motion.spin; loops: Animation.Infinite }
    }
}
