pragma Singleton
import QtQuick
import Quickshell

// Estado compartido del OSD (volumen y brillo): lo escribe modules/osd/Osd.qml
// y lo lee la isla central de la barra, que lo muestra como isla dinámica.
Singleton {
    property string kind: "volume"     // "volume" | "brightness"
    property real value: 0
    property bool muted: false
    property bool showing: false
    property bool islandAvailable: false   // la isla central está visible: el OSD va ahí
}
