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
    property color borderColor: Theme.smokeBorder
    // Sin sombra externa: con el blur de Hyprland (ignore_alpha = 0) cualquier capa
    // semitransparente alrededor del vidrio se desenfoca y deja aros escalonados.
    // Se conserva la propiedad para no romper a quien la asigne.
    property bool  shadow: false
    property bool  highlight: true     // brillo especular en el borde superior
    property bool  veil: false         // velo de cristal ahumado: brillo suave en toda la superficie
    property real  padding: 0

    default property alias content: body.data

    implicitWidth: body.childrenRect.width + padding * 2
    implicitHeight: body.childrenRect.height + padding * 2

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

        // Velo ahumado (el de los widgets): claro arriba, casi nada abajo
        Rectangle {
            visible: root.veil
            anchors.fill: parent
            radius: root.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.08 : 0.18) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.025 : 0.06) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.01 : 0.03) }
            }
        }
        // Reflejo especular en tarjetas rectangulares: las grandes (paneles, lanzador) lo llevan en su
        // 20 % superior y con caída larga, como la luz curva sobre un vidrio grueso; las chicas, una franja corta
        Rectangle {
            readonly property bool big: root.height >= 220
            visible: root.highlight && root.radius < Math.min(root.width, root.height) * 0.4
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            height: big ? parent.height * 0.2 : Math.min(parent.height / 2, 24)
            radius: Math.max(0, root.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.08 : 0.30) }
                GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.035 : 0.14) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        // Segundo canto especular, 1 px hacia adentro: el borde se lee como un vidrio con grosor
        Rectangle {
            visible: root.highlight && root.width > 24 && root.height > 24
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, root.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.05 : 0.30)
        }
        // Filo especular de 1 px arriba: funciona también en píldoras completas (barra, dock)
        Rectangle {
            visible: root.highlight && parent.width > 24
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            width: Math.max(0, parent.width - Math.min(parent.height, root.radius * 2) - 4)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.36 : 0.68) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.48 : 0.85) }
                GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.36 : 0.68) }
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
