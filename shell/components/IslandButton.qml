import QtQuick
import "../theme"

// Zona clicable dentro de una isla: hover sutil (Motion.fast) y pulsación elástica.
// Pon el contenido como hijo; el botón toma el tamaño del contenido + padding.
//
//   IslandButton { onClicked: …; Icon { name: "bell" } }
Item {
    id: root

    signal clicked()
    property real padding: Theme.space2
    property real radius: Theme.radiusFull
    property bool hovered: hover.hovered
    property string label: ""        // nombre para el lector de pantalla
    default property alias content: inner.data

    implicitWidth: Math.max(Theme.hitSize, inner.childrenRect.width + padding * 2)
    implicitHeight: Theme.hitSize

    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2)
        color: tap.pressed ? Theme.pressTint : Theme.hoverTint
        opacity: root.hovered || tap.pressed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }

    Item {
        id: inner
        anchors.centerIn: parent
        width: childrenRect.width
        height: childrenRect.height
        property real s: tap.pressed ? 0.92 : 1.0
        scale: s
        Behavior on s {
            SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon }
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.clicked() }
    KeyArea { name: root.label; radius: root.radius; onActivated: root.clicked() }
}
