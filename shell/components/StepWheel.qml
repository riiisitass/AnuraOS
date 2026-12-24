import QtQuick

// Rueda en pasos enteros: el panel táctil (y los mouse de rueda fina) mandan decenas de fracciones por gesto,
// y tratar cada una como un paso mandaba el volumen al tope o saltaba varios escritorios.
WheelHandler {
    property real acc: 0
    signal step(int dir)        // 1 hacia arriba, -1 hacia abajo
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: e => {
        const d = e.angleDelta.y
        if (d * acc < 0) acc = 0
        acc += d
        if (Math.abs(acc) >= 120) { const up = acc > 0; acc = 0; step(up ? 1 : -1) }
    }
}
