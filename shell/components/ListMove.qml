import QtQuick
import "../theme"

// Las demás filas se corren a su nuevo lugar. `settle` termina la entrada de una fila que se cortó a la mitad:
// apagarlo si la fila usa `opacity` para otra cosa.
Transition {
    id: root
    property bool settle: true
    NumberAnimation { property: "y"; duration: Motion.ambient; easing.type: Motion.ambientEasing }
    NumberAnimation { properties: root.settle ? "opacity,scale" : "scale"; to: 1; duration: Motion.fast }
}
