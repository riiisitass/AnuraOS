import QtQuick
import "../theme"

// Saltito de «esto cambió»: se encoge apenas y vuelve pasándose un poco. `Hop { id: hop; target: icono }` y `hop.restart()`.
// El destino no puede tener su `scale` atada a otra cosa.
SequentialAnimation {
    id: root
    property Item target
    property real low: 0.86
    NumberAnimation { target: root.target; property: "scale"; to: root.low; duration: Motion.nudge; easing.type: Easing.OutQuad }
    NumberAnimation { target: root.target; property: "scale"; to: 1; duration: Motion.release; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
}
