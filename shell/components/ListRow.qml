import QtQuick
import "../theme"

// Fila de lista estándar (altura >= 48px, radio 10px, hover/focus/disabled).
Rectangle {
    id: root
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property bool clickable: false
    signal clicked()
    default property alias trailing: slot.data

    width: parent ? parent.width : 320
    height: Math.max(48, textCol.implicitHeight + Theme.space3 * 2)
    radius: Theme.radiusControl
    color: clickable && enabled && (ma.containsMouse || key.activeFocus) ? Theme.surfaceHighest : Theme.surfaceHigh
    border.width: clickable && key.activeFocus ? 2 : 0
    border.color: Theme.accent
    opacity: enabled ? 1.0 : 0.42
    Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

    Icon {
        id: ic
        visible: root.icon !== ""
        x: Theme.space4
        anchors.verticalCenter: parent.verticalCenter
        themeName: root.icon
        size: Theme.iconSize
        color: Theme.textPrimary
    }
    Column {
        id: textCol
        anchors {
            left: ic.visible ? ic.right : parent.left
            leftMargin: ic.visible ? Theme.space3 : Theme.space4
            right: slot.left
            rightMargin: Theme.space3
            verticalCenter: parent.verticalCenter
        }
        spacing: 2
        Txt {
            width: parent.width
            text: root.title
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Txt {
            visible: root.subtitle !== ""
            width: parent.width
            text: root.subtitle
            font.pixelSize: Theme.typeXs
            color: Theme.textMuted
            elide: Text.ElideRight
        }
    }
    Row {
        id: slot
        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
        spacing: Theme.space2
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: root.clickable && root.enabled
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
    KeyArea { id: key; visible: root.clickable; enabled: root.clickable && root.enabled; name: root.title; radius: root.radius; onActivated: root.clicked() }
}
