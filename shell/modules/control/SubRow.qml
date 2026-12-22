import QtQuick
import "../../theme"
import "../../components"

// Fila de un subpanel del Centro de Control (red, dispositivo o micrófono): ícono, nombre y estado;
// la que está en uso va en el acento.
Rectangle {
    id: srow
    property string icon
    property string label
    property string detail
    property bool active: false
    signal clicked()
    width: parent ? parent.width : 0; height: 40; radius: Theme.radiusSm
    color: srMa.containsMouse ? Theme.hoverTint : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Icon { x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; themeName: srow.icon; size: 16; color: srow.active ? Theme.accentPurple : Theme.textPrimary }
    Txt { x: Theme.space2 + 16 + Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - srDet.width - Theme.space3 * 2
          text: srow.label; font.weight: srow.active ? Font.DemiBold : Font.Normal }
    Txt { id: srDet; anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
          width: implicitWidth; text: srow.detail; color: srow.active ? Theme.accentPurple : Theme.textSecondary; font.pixelSize: Theme.labelSize }
    MouseArea { id: srMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: srow.clicked() }
}
