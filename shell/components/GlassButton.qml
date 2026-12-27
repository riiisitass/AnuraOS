import QtQuick
import "../theme"

// Botón del shell: plano tonal (por defecto), pastilla tonal del acento (`accent: true`)
// o acento plano para llamados a la acción (`primary: true`). Sin bordes.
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
    property bool primary: false
    property bool danger: false
    // sobre una tarjeta blanca: de día, tinta suave en vez de blanco sobre blanco. Se nota solo mirando lo que hay detrás
    property bool onCard: carded()
    function carded() {
        if (Theme.isDark) return false
        for (let p = root.parent, i = 0; p && i < 7; p = p.parent, i++)
            if (p.radius > 0 && p.color !== undefined && (Qt.colorEqual(p.color, Theme.surfaceHigh) || Qt.colorEqual(p.color, Theme.surfaceHighest))) return true
        return false
    }
    property color iconTint: "transparent"   // color propio del ícono (p. ej. el punto rojo de grabar)
    property bool iconPulse: false           // el ícono late suave (grabando)
    property string label: ""        // nombre para el lector de pantalla si el botón es solo un ícono
    property real radius: Theme.radiusFull
    property int horizontalPadding: Theme.space4

    implicitHeight: Theme.hitSize
    implicitWidth: row.implicitWidth + horizontalPadding * 2

    // accent: pastilla tonal del acento; primary: acento plano para los llamados a la acción
    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2)
        color: root.primary ? (tap.pressed ? Qt.darker(Theme.accentSolid, 1.12) : hover.hovered ? Qt.lighter(Theme.accentSolid, 1.08) : Theme.accentSolid)
             : root.accent ? (tap.pressed || hover.hovered ? Theme.tonalContainerHover : Theme.tonalContainer)
             : root.danger && hover.hovered ? Qt.alpha(Theme.error, 0.18)
             : tap.pressed ? Theme.pressTint
             : root.onCard && !Theme.isDark ? Theme.inkA(hover.hovered ? 0.10 : 0.06)
             : hover.hovered ? Theme.surfaceHighest
             : Theme.surfaceHigh
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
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
            color: root.iconTint.a > 0 ? root.iconTint : root.primary ? "white" : root.accent ? Theme.inkOnTonal : Theme.textPrimary
            tinted: root.iconTint.a > 0
            SequentialAnimation on opacity {
                running: root.iconPulse; loops: Animation.Infinite
                onRunningChanged: if (!running) parent.opacity = 1
                NumberAnimation { to: 0.35; duration: Motion.pulse; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: Motion.pulse; easing.type: Easing.InOutSine }
            }
        }
        Txt {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            width: implicitWidth
            font.weight: Font.Medium
            color: root.primary ? "white" : root.accent ? Theme.inkOnTonal : root.danger ? Theme.errorInk : Theme.textPrimary
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.clicked() }
    KeyArea { name: root.text || root.label; radius: root.radius; onActivated: root.clicked() }
}
