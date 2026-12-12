import QtQuick
import "../theme"

// Superficie base de Liquid Glass: barra, dock, popovers.
//
//   GlassPanel { elevated: true; radius: Theme.radiusLg; Txt { … } }
//
// El tinte lo pinta QML; el desenfoque del fondo lo hace Hyprland (hypr/glass.lua)
// para los namespaces ranitax-*. La sombra son capas de Rectangle apiladas
// (sin MultiEffect ni Shapes: barato en llvmpipe).
Item {
    id: root

    property bool  elevated: false
    property real  radius: Theme.radiusLg
    property color tint: elevated ? Theme.glassElevated : Theme.glassBase
    property color borderColor: Theme.borderSpecular
    property bool  shadow: true
    property bool  highlight: true     // brillo especular en el borde superior
    property real  padding: 0

    default property alias content: body.data

    implicitWidth: body.childrenRect.width + padding * 2
    implicitHeight: body.childrenRect.height + padding * 2

    // ── Sombra suave: 0 12px 32px rgba(0,0,0,0.45) aproximada ──
    Repeater {
        model: root.shadow ? 4 : 0
        Rectangle {
            required property int index
            readonly property real spread: (index + 1) * 6
            x: -spread / 2
            y: 12 - spread / 2 + index * 2
            width: root.width + spread
            height: root.height + spread
            radius: root.radius + spread / 2
            color: "transparent"
            border.width: spread / 2
            border.color: Qt.rgba(0, 0, 0, 0.10 - index * 0.02)
            antialiasing: true
        }
    }
    Rectangle {
        visible: root.shadow
        y: 8
        width: root.width
        height: root.height
        radius: root.radius
        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.18 : 0.08)
        antialiasing: true
    }

    // ── Vidrio ──
    Rectangle {
        id: glass
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        border.width: 1
        border.color: root.borderColor
        antialiasing: true
        Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        Behavior on border.color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

        // Reflejo especular: degradado blanco que se apaga hacia el centro
        Rectangle {
            visible: root.highlight
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            height: Math.min(parent.height / 2, 24)
            radius: Math.max(0, root.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.08 : 0.30) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
    }

    // Absorbe los clics en zonas vacías de la tarjeta (los overlays cierran con clic fuera)
    property bool blockInput: false
    MouseArea {
        anchors.fill: parent
        enabled: root.blockInput
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
