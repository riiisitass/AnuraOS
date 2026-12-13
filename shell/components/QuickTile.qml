import QtQuick
import "../theme"

// Botón de ajuste rápido (Frame 9): vidrio apagado, gradiente firma encendido.
//   QuickTile { text: "Wi-Fi"; themeIcon: "network-wireless-symbolic"; checked: …; onClicked: … }
Rectangle {
    id: root
    property string text: ""
    property string themeIcon: ""
    property bool checked: false
    property bool available: true
    signal clicked()

    implicitHeight: 52
    // forma según el estado: encendido se vuelve píldora, apagado esquina suave
    radius: checked ? height / 2 : Theme.radiusMd
    Behavior on radius { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.25 } }
    opacity: available ? 1 : 0.45
    color: checked ? "transparent" : hover.hovered ? Theme.pressTint : Theme.hoverTint
    border.width: checked ? 0 : 1
    border.color: Theme.borderSpecular
    gradient: checked ? onGradient : null
    Gradient {
        id: onGradient
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: Theme.accentPurple }
        GradientStop { position: 1.0; color: Qt.lighter(Theme.accentPurple, 1.15) }
    }
    property real s: tap.pressed ? 0.97 : 1
    scale: s
    Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
    Behavior on color { ColorAnimation { duration: Motion.fast } }

    Row {
        x: Theme.space4
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space3
        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: root.themeIcon; size: 18; color: root.checked ? "white" : Theme.textPrimary }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: root.width - Theme.space4 * 2 - 30
            Txt {
                width: parent.width
                text: root.text
                font.weight: Font.Medium
                color: root.checked ? "white" : Theme.textPrimary
                elide: Text.ElideRight
            }
            // sin hardware: lo dice en vez de solo verse apagado
            // con hardware: el estado en palabras, para no depender solo del color
            Txt {
                width: parent.width
                text: !root.available ? "No disponible" : root.checked ? "Encendido" : "Apagado"
                font.pixelSize: Theme.labelSize - 1
                color: root.checked ? Qt.alpha("white", 0.8) : Theme.textSecondary
                elide: Text.ElideRight
            }
        }
    }
    HoverHandler { id: hover; cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { id: tap; enabled: root.available; onTapped: root.clicked() }
}
