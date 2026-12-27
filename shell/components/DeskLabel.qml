import QtQuick
import "../theme"
import "../services"

// Nombre bajo un ícono del escritorio, legible sobre cualquier fondo: tinta sobre claro, blanco sobre oscuro y,
// si debajo hay de las dos cosas (cielo y montaña) o está elegido, una pastilla detrás.
Item {
    id: root
    property string text: ""
    property bool selected: false
    property int lines: 1
    property real deskX: 0      // dónde cae la etiqueta en la pantalla, para mirar el fondo que tiene debajo
    property real deskY: 0
    readonly property int tone: Wallpaper.toneAt(deskX, deskY, width, 34)   // 1 claro · -1 oscuro · 0 mezclado
    readonly property bool lit: tone > 0 && !selected
    implicitHeight: label.implicitHeight
    height: implicitHeight

    Rectangle {
        visible: root.selected || root.tone === 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: -2
        width: Math.min(root.width + 8, label.contentWidth + 12); height: label.contentHeight + 4
        radius: 6
        color: root.selected ? Theme.accentSolid : Qt.rgba(0, 0, 0, 0.46)
    }
    Txt {
        id: label
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: root.text
        font.pixelSize: Theme.labelSize + 1
        font.weight: root.lit ? Font.DemiBold : Font.Medium
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere   // corta en guiones y espacios antes que a mitad de palabra
        maximumLineCount: root.lines
        elide: Text.ElideRight
        color: root.lit ? Theme.ink : "#FFFFFF"
        style: root.selected || root.tone === 0 ? Text.Normal : Text.Raised
        styleColor: root.lit ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)
    }
}
