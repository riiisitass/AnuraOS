import QtQuick
import "../theme"

// Botón unificado del shell: secondary (por defecto), primary (acento sólido),
// accent (pastilla tonal), ghost (transparente con hover) y danger.
// Estados: hover / pressed / focus / disabled. Alto mínimo 40px (Theme.hitSize).
Item {
    id: root

    signal clicked()
    property string text: ""
    property string icon: ""          // nombre del shell (Icon.name)
    property string themeIcon: ""     // ícono del tema (Icon.themeName)
    property bool accent: false
    property bool primary: false
    property bool ghost: false
    property bool danger: false
    property bool pill: false         // true = 999px; false = Theme.radiusControl (10px)
    property bool onCard: carded()
    function carded() {
        if (Theme.isDark) return false
        for (let p = root.parent, i = 0; p && i < 7; p = p.parent, i++)
            if (p.radius > 0 && p.color !== undefined && (Qt.colorEqual(p.color, Theme.surfaceHigh) || Qt.colorEqual(p.color, Theme.surfaceHighest))) return true
        return false
    }
    property color iconTint: "transparent"
    property bool iconPulse: false
    property string label: ""
    property real radius: pill ? Theme.radiusFull : Theme.radiusControl
    property int horizontalPadding: Theme.space4

    implicitHeight: Theme.hitSize
    implicitWidth: row.implicitWidth + horizontalPadding * 2
    opacity: enabled ? 1.0 : 0.42

    Rectangle {
        anchors.fill: parent
        radius: Math.min(root.radius, height / 2)
        color: root.primary ? (tap.pressed ? Qt.darker(Theme.accentSolid, 1.12) : hover.hovered ? Qt.lighter(Theme.accentSolid, 1.08) : Theme.accentSolid)
             : root.accent ? (tap.pressed || hover.hovered ? Theme.tonalContainerHover : Theme.tonalContainer)
             : root.danger ? (tap.pressed ? Qt.alpha(Theme.danger, 0.28) : hover.hovered ? Qt.alpha(Theme.danger, 0.20) : Qt.alpha(Theme.danger, 0.12))
             : root.ghost ? (tap.pressed ? Theme.pressTint : hover.hovered ? Theme.surfaceHigh : "transparent")
             : tap.pressed ? Theme.pressTint
             : root.onCard && !Theme.isDark ? Theme.inkA(hover.hovered ? 0.12 : 0.06)
             : hover.hovered ? Theme.surfaceHighest
             : Theme.surfaceHigh
        border.width: root.primary || root.ghost ? 0 : 1
        border.color: root.danger ? Qt.alpha(Theme.danger, 0.28) : Theme.border
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.space2
        scale: tap.pressed && root.enabled ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Icon {
            visible: root.icon !== "" || root.themeIcon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            themeName: root.themeIcon !== "" ? root.themeIcon : (themeNames[root.icon] ?? "")
            size: 16
            color: root.iconTint.a > 0 ? root.iconTint : root.primary ? "white" : root.accent ? Theme.inkOnTonal : root.danger ? Theme.errorInk : Theme.textPrimary
            tinted: root.iconTint.a > 0 || root.danger
            SequentialAnimation on opacity {
                running: root.iconPulse && root.enabled; loops: Animation.Infinite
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
            font.weight: root.primary ? Font.DemiBold : Font.Medium
            color: root.primary ? "white" : root.accent ? Theme.inkOnTonal : root.danger ? Theme.errorInk : Theme.textPrimary
        }
    }

    HoverHandler { id: hover; enabled: root.enabled; cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { id: tap; enabled: root.enabled; onTapped: root.clicked() }
    KeyArea { enabled: root.enabled; name: root.text || root.label; radius: root.radius; onActivated: root.clicked() }
}
