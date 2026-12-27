import QtQuick
import "../theme"

// Botón de ajuste rápido: plano tonal apagado, pastilla pastel del acento encendido.
//   QuickTile { text: "Wi-Fi"; themeIcon: "network-wireless-symbolic"; checked: …; onClicked: … }
Rectangle {
    id: root
    property string text: ""
    property string themeIcon: ""
    property bool checked: false
    property bool available: true
    signal clicked()

    implicitHeight: 52
    // radio firme y uniforme para que la grilla se vea ordenada
    radius: Theme.radiusMd
    opacity: available ? 1 : 0.45
    // apagado: plano tonal; encendido: pastilla pastel del acento (sin bordes ni degradado)
    color: checked ? (hover.hovered ? Theme.tonalContainerHover : Theme.tonalContainer)
         : hover.hovered ? Theme.surfaceHighest : Theme.surfaceHigh
    property real s: tap.pressed ? 0.97 : 1
    scale: s
    Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: Motion.qtEpsilon } }
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    // el ícono confirma el cambio, también si lo hizo otro (un atajo, el modo avión)
    property bool ready: false
    Component.onCompleted: Qt.callLater(() => root.ready = true)
    onCheckedChanged: if (ready) hop.restart()
    Hop { id: hop; target: ico; low: 0.78 }
    readonly property color ink: checked ? Theme.inkOnTonal : Theme.textPrimary

    Row {
        x: Theme.space4
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.space3
        Icon { id: ico; anchors.verticalCenter: parent.verticalCenter; themeName: root.themeIcon; size: 18; color: root.ink }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: root.width - Theme.space4 * 2 - 30
            Txt {
                width: parent.width
                text: root.text
                font.weight: Font.Medium
                color: root.ink
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                elide: Text.ElideRight
            }
            // sin hardware: lo dice en vez de solo verse apagado
            // con hardware: el estado en palabras, para no depender solo del color
            Txt {
                width: parent.width
                text: !root.available ? "No disponible" : root.checked ? "Activado" : "Desactivado"
                font.pixelSize: Theme.labelSize - 1
                color: root.checked ? Qt.alpha(Theme.inkOnTonal, 0.75) : Theme.textSecondary
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                elide: Text.ElideRight
            }
        }
    }
    HoverHandler { id: hover; cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { id: tap; enabled: root.available; onTapped: root.clicked() }
    KeyArea { enabled: root.available; name: root.text; role: Accessible.CheckBox; checked: root.checked; onActivated: root.clicked() }
}
