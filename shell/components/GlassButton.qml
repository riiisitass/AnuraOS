import QtQuick
import "../theme"

// Botón del shell: vidrio (por defecto) o gradiente firma (`accent: true`).
// Alto 36 px, ícono opcional (Icon.name o themeName) + texto.
//
//   GlassButton { text: "Abrir"; accent: true; onClicked: … }
Item {
    id: root

    signal clicked()
    property string text: ""
    property string icon: ""          // nombre del shell (Icon.name)
    property string themeIcon: ""     // ícono del tema (Icon.themeName)
    property bool accent: false
    property bool danger: false
    property color iconTint: "transparent"   // color propio del ícono (p. ej. el punto rojo de grabar)
    property bool iconPulse: false           // el ícono late suave (grabando)
    property bool focused: false      // resaltado de teclado
    property real radius: Theme.radiusFull
    property int horizontalPadding: Theme.space4

    implicitHeight: Theme.hitSize
    implicitWidth: row.implicitWidth + horizontalPadding * 2

    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2)
        visible: root.accent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.accentPurple }
            GradientStop { position: 1.0; color: Theme.accentCyan }
        }
        opacity: hover.hovered ? 1 : 0.92
    }
    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2)
        visible: !root.accent
        color: root.danger && hover.hovered ? Qt.alpha(Theme.error, 0.22)
             : tap.pressed ? Theme.pressTint
             : hover.hovered ? Theme.hoverTint
             : Qt.alpha(Theme.glassElevated, 0.6)
        border.width: 1
        border.color: root.focused ? Theme.accentPurple : Theme.borderSpecular
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }
    Rectangle {     // anillo de foco para el botón de gradiente
        anchors.fill: parent
        anchors.margins: -3
        radius: Math.min(root.radius, height / 2) + 3
        color: "transparent"
        border.width: 2
        border.color: Qt.alpha(Theme.accentCyan, 0.7)
        visible: root.accent && root.focused
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.space2
        scale: tap.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Icon {
            visible: root.icon !== "" || root.themeIcon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            themeName: root.themeIcon !== "" ? root.themeIcon : (themeNames[root.icon] ?? "")
            size: 16
            color: root.iconTint.a > 0 ? root.iconTint : Theme.textPrimary
            tinted: root.iconTint.a > 0
            SequentialAnimation on opacity {
                running: root.iconPulse; loops: Animation.Infinite
                onRunningChanged: if (!running) parent.opacity = 1
                NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
        }
        Txt {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            width: implicitWidth
            font.weight: Font.Medium
            color: root.accent ? "white" : root.danger ? Theme.error : Theme.textPrimary
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.clicked() }
}
