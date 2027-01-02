import QtQuick
import "../theme"

// Superficie base Tonal Translúcido: barra, dock, popovers.
//
//   GlassPanel { elevated: true; radius: Theme.radiusLg; Txt { … } }
//
// El tinte lo pinta QML; el desenfoque del fondo lo hace Hyprland (hypr/glass.lua)
// para los namespaces anura-*. Sin sombra QML (ver abajo) ni MultiEffect ni Shapes.
Item {
    id: root

    property bool  elevated: false
    property real  radius: Theme.radiusPanel
    property color tint: elevated ? Theme.surfaceBase : Theme.surfaceGlass
    property color borderColor: Theme.panelBorder
    property bool  shadow: false
    property bool  highlight: true
    property bool  veil: false
    property real  padding: 0

    default property alias content: body.data

    implicitWidth: body.childrenRect.width + padding * 2
    implicitHeight: body.childrenRect.height + padding * 2

    // ── Vidrio ──
    // Un plano tonal semitransparente: el blur de Hyprland hace el esmerilado. Borde solo si el color
    // lo pide (de día, un halo casi imperceptible para no perderse contra el blanco del fondo).
    Rectangle {
        id: glass
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        border.width: root.borderColor.a > 0 ? 1 : 0
        border.color: root.borderColor
        antialiasing: true
        Behavior on border.color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
    }
    // Canto interior especular de 1px para el filo de vidrio (sin costo de shader)
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        visible: root.highlight && !Theme.flat && Theme.glassInnerEdge.a > 0
        border.width: 1
        border.color: Theme.glassInnerEdge
        antialiasing: true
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
