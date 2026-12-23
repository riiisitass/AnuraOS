pragma Singleton
import QtQuick
import Quickshell

// Recortes fijados en pantalla (Captura › «Fijar»): los dibuja modules/capture/PinLayer.qml, que solo
// existe mientras hay alguno. Cada imagen vive en la carpeta temporal de la sesión y se borra al cerrarla.
Singleton {
    id: root
    property alias model: pins
    readonly property int count: pins.count
    property var screen: null
    property int _n: 0
    ListModel { id: pins }
    // las que quedaron si el escritorio se reinició con recortes a la vista: viven en RAM
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", 'rm -f -- "$1"/anura-fijado-*.png', "limpiar", dir])
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    function nextPath() { return dir + "/anura-fijado-" + Date.now() + "-" + (_n++) + ".png" }
    function add(path, x, y, w, h) { pins.append({ path: path, px: x, py: y, pw: w, ph: h }) }
    function drop(path) { Quickshell.execDetached(["rm", "-f", "--", path]) }
    function removeAt(i) {
        if (i < 0 || i >= pins.count) return
        drop(pins.get(i).path); pins.remove(i)
        if (!pins.count) gc()
    }
    function copy(i) {
        Quickshell.execDetached(["sh", "-c", 'wl-copy < "$1"', "copiar", pins.get(i).path])
        Notifs.toast("Imagen copiada", "", "edit-copy-symbolic")
    }
}
