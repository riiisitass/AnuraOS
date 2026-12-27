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
    maximumLineCount: wrapMode === Text.NoWrap ? 1 : 12    // quien pide varias líneas las tiene: antes se cortaba en la primera
    lineHeight: 1.0
    // dentro de algo agrandado (widgets «Grande»), curvas: nítidas a cualquier tamaño
    property Item _host: null
    renderType: _host && _host.contentScale !== 1 ? Text.CurveRendering : Text.NativeRendering
    // cifras de ancho fijo en todo el shell: relojes, porcentajes y velocidades no «bailan» al cambiar
    font.features: { "tnum": 1 }
    // títulos grandes con letras un poco más juntas (−2 %), como en el diseño; el texto chico queda igual.
    // Se aplica al cambiar el tamaño (no como enlace: letterSpacing es parte de «font» y daba un bucle)
    property int _trackedPx: -1
    function _track() {
        const px = font.pixelSize
        if (px === _trackedPx) return
        _trackedPx = px
        if (px >= 20) font.letterSpacing = -px * 0.02
    }
    onFontChanged: _track()
    Component.onCompleted: { _track(); for (let p = parent; p; p = p.parent) if (p.contentScale !== undefined) { _host = p; break } }
    Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
}
