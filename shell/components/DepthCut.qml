import QtQuick
import "../theme"
import "../services"

// El personaje del fondo, encima del reloj (efecto profundidad, services/Depth.qml). Es una imagen fija del
// tamaño de la pantalla, alineada píxel a píxel con el fondo: sin shaders ni nada que se mueva solo.
Image {
    id: root
    property real sw: width                  // tamaño de la pantalla
    property real sh: height
    property rect view                       // solo este pedazo de la pantalla (vacío = toda): ocupa mucho menos
    property bool live: true                 // solo ocupa memoria mientras se ve
    property rect clock                      // la hora, en coordenadas de la pantalla
    property real zoom: 1                    // acercamiento con que se ve el fondo ahora
    property real fitZoom: 1                 // el que tendrá quieto: con ese se decide si la hora se lee
    property bool free: false                // escritorio: basta con que el personaje toque el widget
    readonly property bool on: live && (free ? Depth.cover(clock.x, clock.y, clock.width, clock.height, sw, sh, fitZoom) > 0.002 : Depth.fits(clock.x, clock.y, clock.width, clock.height, sw, sh, fitZoom))
    readonly property bool part: view.width > 0
    // el fondo llena la pantalla recortándose (PreserveAspectCrop): para un pedazo se hace la misma cuenta a mano
    readonly property real k: on ? Math.max(sw / Depth.info.ancho, sh / Depth.info.alto) : 1
    readonly property real dpr: Screen.devicePixelRatio
    source: on ? Depth.cut : ""
    fillMode: part ? Image.Stretch : Image.PreserveAspectCrop
    sourceSize: !on ? undefined : part ? Qt.size(Math.round(Depth.info.ancho * k * dpr), Math.round(Depth.info.alto * k * dpr))
        : Qt.size(Math.min(2560, Math.ceil(width * dpr)), 0)
    sourceClipRect: on && part ? Qt.rect((view.x - (sw - Depth.info.ancho * k) / 2) * dpr, (view.y - (sh - Depth.info.alto * k) / 2) * dpr, view.width * dpr, view.height * dpr) : undefined
    asynchronous: true
    mipmap: true
    scale: zoom
    opacity: status === Image.Ready ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
}
