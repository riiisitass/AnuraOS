import QtQuick
import "../theme"

// Deslizador grueso del Centro de control (bento): una cápsula de 44 px que se llena con el gradiente
// firma, con el ícono dentro y el porcentaje a la derecha. Toda la cápsula es la zona de arrastre.
//
//   ThickSlider { value: …; themeIcon: "display-brightness-symbolic"; label: "Brillo"; onMoved: v => … }
Item {
    id: root

    property real value: 0
    property string themeIcon: ""
    property string label: ""
    signal moved(real v)
    signal iconClicked()

    implicitHeight: 44
    implicitWidth: 240
    readonly property real _v: Math.max(0, Math.min(1, value))

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.surfaceHigh
        clip: true

        Rectangle {
            // el relleno nunca es más angosto que la cápsula del ícono: se lee como «mínimo»
            width: Math.max(track.height, track.width * root._v)
            height: parent.height
            radius: height / 2
            color: Theme.accentSolid
            Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        }
    }
    Icon {
        id: ico
        x: (root.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        themeName: root.themeIcon
        size: 18
        color: "white"
        MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.iconClicked() }
    }
    Txt {
        anchors { left: ico.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
        width: Math.max(0, root.width - x - pct.width - Theme.space4 * 2)
        text: root.label
        font.weight: Font.Medium
        color: root._v > 0.3 ? "white" : Theme.textPrimary
    }
    Txt {
        id: pct
        anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
        width: implicitWidth
        text: Math.round(root._v * 100) + " %"
        font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
        color: root._v > 0.92 ? "white" : Theme.textSecondary
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.leftMargin: root.height      // el ícono tiene su propio clic (silenciar)
        cursorShape: Qt.PointingHandCursor
        function set(mx) { root.moved(Math.max(0, Math.min(1, (mx + root.height) / root.width))) }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x) }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root._v + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
