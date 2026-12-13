import QtQuick
import "../theme"

// Interruptor Liquid Glass: píldora con el acento cuando está encendido.
Rectangle {
    id: root
    property bool checked: false
    signal toggled(bool on)
    width: 44; height: 26; radius: 13
    color: checked ? Theme.accentPurple : Theme.pressTint
    border.width: checked ? 0 : 1
    border.color: Theme.borderSpecular
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    // perilla con forma según el estado: chica apagada, grande encendida, más grande al presionar
    Rectangle {
        property real d: ma.pressed ? 22 : root.checked ? 20 : 14
        width: d; height: width; radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 3 : (ma.pressed ? 2 : 6)
        color: root.checked ? "white" : Theme.textSecondary
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }
    MouseArea { id: ma; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.checked) }
}
