import QtQuick
import QtQuick.Effects
import "../theme"

// Símbolo de AnuraOS (5B «Salto asimétrico»), con sus dos tamaños ópticos:
// «sm» hasta 24 px (gota más grande y corte más ancho) y «display» por encima.
// Tinta: blanco en modo oscuro y #11151E en modo claro; sobre una insignia de color, siempre blanco.
// La sombra suave es solo para cuando flota sobre el fondo de pantalla de noche (bloqueo);
// dentro de la interfaz va sin sombra, el vidrio ya da el contraste.
//
//   AnuraLogo { size: 16 }                     // barra: tinta del tema
//   AnuraLogo { size: 24; onAccent: true }     // dock: blanco sobre el degradado
//   AnuraLogo { size: 72; shadow: Theme.isDark } // bloqueo de noche
Item {
    id: root

    property int size: 24
    property bool onAccent: false
    property bool shadow: false
    readonly property bool small: size <= 24
    readonly property bool white: onAccent || Theme.isDark

    implicitWidth: size
    implicitHeight: size

    Image {
        id: img
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/anura-" + (root.small ? "sm" : "display") + "-" + (root.white ? "blanco" : "tinta") + ".svg")
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        layer.enabled: root.shadow
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.45)
            shadowBlur: 0.6
            shadowVerticalOffset: 2
            shadowHorizontalOffset: 0
        }
    }
}
