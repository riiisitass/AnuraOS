import QtQuick
import "../theme"

// Deslizador horizontal de vidrio: pista + relleno con el gradiente firma + perilla.
// `value` 0..1; emite moved(v) al arrastrar o hacer clic.
Item {
    id: root

    property real value: 0
    property bool enabled_: true
    signal moved(real v)

    implicitHeight: 28
    implicitWidth: 200

    readonly property real _v: Math.max(0, Math.min(1, value))

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.hoverTint
        border.width: 1
        border.color: Theme.borderSpecular

        Rectangle {
            width: Math.max(height, track.width * root._v)
            height: parent.height
            radius: 3
            opacity: root.enabled_ ? 1 : 0.4
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.accentPurple }
                GradientStop { position: 1.0; color: Theme.accentCyan }
            }
        }
    }
    Rectangle {
        id: knob
        width: 16; height: 16; radius: 8
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) * root._v
        color: "white"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.15)
        scale: drag.pressed || hh.hovered ? 1.15 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(mx) { root.moved(Math.max(0, Math.min(1, mx / width))) }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x) }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root._v + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    HoverHandler { id: hh }
}
