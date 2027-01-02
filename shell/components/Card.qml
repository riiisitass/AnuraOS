import QtQuick
import "../theme"

// Tarjeta tonal estándar (radio 16px, padding 16px, canto interior opcional).
Rectangle {
    id: root
    property real padding: Theme.space4
    property bool glass: false
    default property alias content: inner.data

    radius: Theme.radiusCard
    color: glass ? Theme.surfaceGlass : Theme.surfaceHigh
    border.width: 1
    border.color: Theme.border
    implicitWidth: inner.implicitWidth + padding * 2
    implicitHeight: inner.implicitHeight + padding * 2
    antialiasing: true

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        visible: root.glass && !Theme.flat
        border.width: 1
        border.color: Theme.glassInnerEdge
    }

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
