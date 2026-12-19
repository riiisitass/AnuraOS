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
    property color borderColor: Theme.glassOuterBorder
    // Sin sombra externa: con el blur de Hyprland (ignore_alpha = 0) cualquier capa
    // semitransparente alrededor del vidrio se desenfoca y deja aros escalonados.
    // Se conserva la propiedad para no romper a quien la asigne.
    property bool  shadow: false
    property bool  highlight: true     // bisel interior y filo especular superior
    property bool  veil: true          // tinte direccional: volumen muy sutil de arriba abajo
    property real  padding: 0

    default property alias content: body.data

    implicitWidth: body.childrenRect.width + padding * 2
    implicitHeight: body.childrenRect.height + padding * 2

    // ── Vidrio ──
    // Bisel óptico de 1 px: borde exterior (separa del fondo) + canto luminoso 1 px adentro + filo de luz
    // cenital arriba. Sin franjas anchas: en modo claro ensuciaban el vidrio.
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

        // Velo vertical casi imperceptible: da volumen sin agrisar
        Rectangle {
            visible: root.veil
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, root.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.06 : 0.28) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.0 : 0.04) }
            }
        }
        // Bisel interior luminoso, 1 px hacia adentro: el canto del vidrio pulido
        Rectangle {
            visible: root.highlight && root.width > 16 && root.height > 16
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, root.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Theme.glassBevel
            antialiasing: true
        }
        // Filo especular de 1 px arriba (luz cenital): funciona también en píldoras completas (barra, dock)
        Rectangle {
            visible: root.highlight && parent.width > 24
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            width: Math.max(0, parent.width - Math.min(parent.height, root.radius * 2) - 4)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, Theme.glassSpecular * 0.7) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, Theme.glassSpecular) }
                GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, Theme.glassSpecular * 0.7) }
                GradientStop { position: 1.0; color: "transparent" }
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
