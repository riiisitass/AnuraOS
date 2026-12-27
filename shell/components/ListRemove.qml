import QtQuick
import "../theme"

// Sale una fila: más corto que entrar, para no hacer esperar
Transition {
    NumberAnimation { property: "opacity"; to: 0; duration: Motion.press; easing.type: Motion.fastEasing }
    NumberAnimation { property: "scale"; to: 0.94; duration: Motion.fast; easing.type: Motion.fastEasing }
}
