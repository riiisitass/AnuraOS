import QtQuick
import "../theme"

// Pila dibujada con Rectangles (nivel real, color semántico, rayo al cargar).
Item {
    id: root

    property real level: 1.0          // 0..1
    property bool charging: false
    property color color: Theme.textPrimary

    readonly property color _fill: charging ? Theme.success
                                 : level <= 0.15 ? Theme.error
                                 : level <= 0.30 ? Theme.warning
                                 : color

    implicitWidth: 24
    implicitHeight: 12

    Rectangle {
        id: shell
        width: parent.width - 2
        height: parent.height
        radius: 3.5
        color: "transparent"
        border.width: 1.4
        border.color: root.color
        opacity: 0.85

        Rectangle {
            x: 2.2; y: 2.2
            height: parent.height - 4.4
            width: Math.max(1.5, (parent.width - 4.4) * Math.max(0, Math.min(1, root.level)))
            radius: 1.6
            color: root._fill
            Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on color { ColorAnimation { duration: Motion.ambient } }
        }
    }
    Rectangle {   // borne
        anchors { left: shell.right; leftMargin: 0.5; verticalCenter: shell.verticalCenter }
        width: 1.6; height: 4.5; radius: 0.8
        color: root.color
        opacity: 0.85
    }
    Icon {
        visible: root.charging
        anchors.centerIn: shell
        name: "bolt"
        size: 10
        strokeWidth: 2.4
        color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(1, 1, 1, 0.95)
    }
}
