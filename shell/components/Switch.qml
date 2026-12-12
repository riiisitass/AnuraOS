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
    Rectangle {
        width: 20; height: 20; radius: 10
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 3 : 3
        color: "white"
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }
    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.checked) }
}
