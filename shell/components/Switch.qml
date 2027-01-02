import QtQuick
import "../theme"

// Interruptor tonal unificado: área táctil accesible >= 40px, estados hover/focus/disabled.
Rectangle {
    id: root
    property bool checked: false
    property string label: ""
    signal toggled(bool on)
    width: 44; height: 26; radius: Theme.radiusFull
    opacity: enabled ? 1.0 : 0.42
    color: checked
        ? (ma.containsMouse && enabled ? Theme.accentHover : Theme.accentSolid)
        : (Theme.isDark ? (ma.containsMouse && enabled ? Qt.rgba(1, 1, 1, 0.22) : Theme.surfaceHighest) : Theme.inkA(ma.containsMouse && enabled ? 0.24 : 0.16))
    Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

    Rectangle {
        property real d: ma.pressed && root.enabled ? 20 : root.checked ? 18 : 16
        width: d; height: d; radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 4 : 4
        color: root.checked ? "white" : (Theme.isDark ? Theme.textPrimary : "#FFFFFF")
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on d { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -8
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
    KeyArea { enabled: root.enabled; name: root.label; role: Accessible.CheckBox; checked: root.checked; onActivated: root.toggled(!root.checked) }
}
