import QtQuick
import Quickshell
import "../services"

// Overlay de uso ocasional: se crea al abrirlo y se libera 8 s después de cerrarlo.
// Ahorra memoria y hace más liviano el arranque del shell.
LazyLoader {
    id: root
    required property string name
    property bool keep: false
    property bool ahead: false      // se abrirá enseguida: se crea antes
    active: keep || ahead || Overlays.active === name
    readonly property bool _open: Overlays.active === name
    on_OpenChanged: if (_open) { off.stop(); keep = true } else off.restart()
    onKeepChanged: if (keep && !_open) off.restart()   // cargado por adelantado: se suelta si nunca se abre
    onActiveChanged: if (!active) Qt.callLater(gc)
    property Timer off: Timer { interval: 8000; onTriggered: if (root.item && root.item.working) restart(); else root.keep = false }
}
