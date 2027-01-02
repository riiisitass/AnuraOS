import QtQuick
import "../theme"

// Botón de radio unificado (target >= 40px, estados hover/active/focus/disabled).
Item {
    id: root
    property bool checked: false
    property string text: ""
    property string label: text
    signal picked()

    implicitHeight: Theme.hitSize
    implicitWidth: row.implicitWidth + Theme.space2
    opacity: enabled ? 1.0 : 0.42

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space3

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20; radius: Theme.radiusFull
            color: ma.containsMouse && root.enabled && !root.checked ? Theme.surfaceHighest : Theme.surfaceHigh
            border.width: root.checked ? 6 : 1
            border.color: root.checked ? Theme.accentSolid : Theme.border
            Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            Behavior on border.width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        }
        Txt {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            text: root.text
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.picked()
    }
    KeyArea { enabled: root.enabled; name: root.label; role: Accessible.RadioButton; checked: root.checked; radius: Theme.radiusFull; onActivated: root.picked() }
}
