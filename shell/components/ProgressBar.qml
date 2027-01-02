import QtQuick
import "../theme"
import "../services"

// Barra de progreso determinada o indeterminada (respeta Prefs.calm).
Rectangle {
    id: root
    property real value: 0
    property bool indeterminate: false
    property color fillColor: Theme.accentSolid

    implicitWidth: 200
    implicitHeight: 6
    radius: height / 2
    color: Theme.surfaceHigh
    clip: true

    Rectangle {
        visible: !root.indeterminate
        height: parent.height
        radius: height / 2
        width: Math.max(0, Math.min(1, root.value)) * parent.width
        color: root.fillColor
        Behavior on width { NumberAnimation { duration: Motion.medium; easing.type: Motion.fastEasing } }
    }
    Rectangle {
        id: slide
        visible: root.indeterminate
        height: parent.height
        width: parent.width * 0.35
        radius: height / 2
        color: root.fillColor
        x: Prefs.calm ? parent.width * 0.32 : -width
        SequentialAnimation on x {
            running: root.indeterminate && root.visible && !Prefs.calm
            loops: Animation.Infinite
            NumberAnimation { from: -slide.width; to: root.width; duration: Motion.spin; easing.type: Easing.InOutQuad }
        }
    }
}
