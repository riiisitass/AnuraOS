import QtQuick
import "../theme"
import "../services"

// Bloque Skeleton de carga (sin saltos de layout, respeta Prefs.calm).
Rectangle {
    id: root
    implicitWidth: 160
    implicitHeight: 16
    radius: Theme.radiusControl
    color: Theme.surfaceHigh

    SequentialAnimation on opacity {
        running: root.visible && !Prefs.calm
        loops: Animation.Infinite
        NumberAnimation { to: 0.48; duration: Motion.pulse; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: Motion.pulse; easing.type: Easing.InOutSine }
    }
}
