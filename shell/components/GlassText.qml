import QtQuick
import "../theme"

// Texto grande con acabado: sólido, de cristal o con borde (shaders/cristal.frag). Quieto no cuesta nada:
// se dibuja de nuevo solo cuando cambia el texto. Sin el shader queda el texto normal.
Item {
    id: root
    property alias text: t.text
    property alias font: t.font
    property color ink: Theme.textPrimary
    property color light: "white"            // color del canto en «Cristal»
    property bool glass: false
    property color edge: "transparent"       // borde por fuera
    property bool shadow: false
    property bool plain: false               // sin efecto (la foto que sigue al puntero al arrastrar)
    property real res: 1                     // agrandado por el widget: textura más fina
    readonly property bool fx: !plain && (glass || edge.a > 0 || shadow)
    readonly property real w: Math.max(1.2, t.font.pixelSize * 0.026)
    readonly property int pad: Math.ceil(w * 4)
    implicitWidth: t.implicitWidth
    implicitHeight: t.implicitHeight
    Item {
        x: -root.pad; y: -root.pad
        width: t.implicitWidth + root.pad * 2; height: t.implicitHeight + root.pad * 2
        layer.enabled: root.fx && width > 0
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(width * root.res * Screen.devicePixelRatio), Math.ceil(height * root.res * Screen.devicePixelRatio))
        layer.effect: ShaderEffect {
            fragmentShader: Qt.resolvedUrl("../shaders/cristal.frag.qsb")
            property size uPx: Qt.size(1 / width, 1 / height)
            property real uWidth: root.w
            property real uFill: root.glass ? 0.34 : 1
            property real uRim: root.glass ? 1 : 0
            property real uShadow: root.shadow ? 0.75 : 0
            property color uInk: root.ink
            property color uLight: root.light
            property color uEdge: root.edge
        }
        Txt {
            id: t
            x: root.pad; y: root.pad; width: implicitWidth
            color: root.fx ? "white" : root.glass ? Qt.alpha(root.ink, 0.5) : root.ink
            renderType: root.fx ? Text.CurveRendering : _host && _host.contentScale !== 1 ? Text.CurveRendering : Text.NativeRendering
        }
    }
}
