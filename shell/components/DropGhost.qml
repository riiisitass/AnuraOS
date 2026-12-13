import QtQuick
import "../theme"

// Marca de «aquí va a quedar» al arrastrar un widget o un ícono del escritorio:
// vidrio claro con canto de luz, sin relleno de color, que se desliza al lugar nuevo.
Rectangle {
    id: g
    property bool shown: true
    radius: Theme.radiusLg
    color: Qt.alpha(Theme.textPrimary, 0.08)
    border.width: 1.5
    border.color: Qt.alpha(Theme.textPrimary, 0.45)
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
    Behavior on y { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
    // brillo interior suave arriba, como el canto especular de los paneles
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.height / 2
        radius: parent.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.textPrimary, 0.10) }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
