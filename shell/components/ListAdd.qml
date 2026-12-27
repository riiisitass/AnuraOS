import QtQuick
import "../theme"

// Entra una fila en una lista. Con ListRemove y ListMove, todas las listas se mueven igual.
// El modelo tiene que avisar qué cambió (ScriptModel o ListModel): con un arreglo suelto la lista se rehace entera y no hay animación.
Transition {
    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.release; easing.type: Motion.ambientEasing }
    NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
}
