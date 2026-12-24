import QtQuick
import Quickshell

// Ventana breve (avisos, OSD, fundidos): existe solo mientras `wanted` y unos segundos más, para que termine su
// salida animada y no se vuelva a crear con cada pulsación seguida de una tecla.
LazyLoader {
    id: root
    required property bool wanted
    property bool _linger: false
    active: wanted || _linger
    onWantedChanged: if (wanted) { _linger = true; _off.stop() } else _off.restart()
    onActiveChanged: if (!active) Qt.callLater(gc)
    property Timer _off: Timer { interval: 4000; onTriggered: root._linger = false }
}
