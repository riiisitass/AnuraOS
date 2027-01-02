import QtQuick
import "../theme"

// Casilla de verificación unificada (target >= 40px, estados hover/active/focus/disabled).
Item {
    id: root
    property bool checked: false
    property string text: ""
    property string label: text
    signal toggled(bool on)

    implicitHeight: Theme.hitSize
    implicitWidth: row.implicitWidth + Theme.space2
    opacity: enabled ? 1.0 : 0.42

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space3

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20; radius: 6
            color: root.checked ? (ma.containsMouse && root.enabled ? Theme.accentHover : Theme.accentSolid)
                                : (ma.containsMouse && root.enabled ? Theme.surfaceHighest : Theme.surfaceHigh)
            border.width: root.checked ? 0 : 1
            border.color: Theme.border
            Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            Icon {
                anchors.centerIn: parent
                themeName: "object-select-symbolic"
                size: 13
                color: "white"
                tinted: true
                opacity: root.checked ? 1 : 0
                scale: root.checked ? 1 : 0.6
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            }
        }
        Txt {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            text: root.text
            font.weight: Font.Normal
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
    KeyArea { enabled: root.enabled; name: root.label; role: Accessible.CheckBox; checked: root.checked; radius: 6; onActivated: root.toggled(!root.checked) }
}
