import QtQuick
import "../theme"

// Texto base del shell: tipografía, color y centrado vertical consistentes.
// Una línea por defecto (elide). Para multilínea: wrapMode + maximumLineCount.
Text {
    font.family: Theme.fontUi
    font.pixelSize: Theme.bodySize
    color: Theme.textPrimary
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    maximumLineCount: 1
    lineHeight: 1.0
    renderType: Text.NativeRendering
    Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
}
