import QtQuick
import "../theme"

// Casilla de la grilla al acomodar íconos y widgets: contorno fino de luz, casi sin relleno.
//   strength: 1 = la casilla destino; menos = las vecinas (se desvanecen con la distancia)
Rectangle {
    id: g
    property bool shown: true
    property real strength: 1
    property real fade: 1
    property bool animate: true
    radius: Theme.radiusLg
    color: Qt.alpha(Theme.textPrimary, 0.015 + 0.07 * strength)
    border.width: 1.5
    border.color: Qt.alpha(Theme.textPrimary, 0.12 + 0.55 * strength)
    opacity: shown ? fade : 0
    Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    Behavior on x { enabled: g.animate; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
    Behavior on y { enabled: g.animate; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
    // brillo suave arriba
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1.5 }
        height: parent.height * 0.5
        radius: parent.radius - 1.5
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.textPrimary, 0.05 * g.strength) }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
