import QtQuick
import "../theme"

// Deslizador tonal unificado: target accesible 40px, foco visible y estado disabled.
Item {
    id: root

    property real value: 0
    property bool enabled_: true
    readonly property bool isActive: enabled && enabled_
    property string label: ""
    signal moved(real v)

    implicitHeight: Theme.hitSize
    implicitWidth: 200
    opacity: isActive ? 1.0 : 0.42

    readonly property real _v: Math.max(0, Math.min(1, value))

    activeFocusOnTab: isActive
    readonly property bool keyArea: true
    readonly property int minimumValue: 0
    readonly property int maximumValue: 1
    readonly property real stepSize: 0.05
    function nudge(d) { if (root.isActive) root.moved(Math.max(0, Math.min(1, root._v + d))) }
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.focusable: isActive
    Accessible.focused: activeFocus
    Accessible.onIncreaseAction: nudge(stepSize)
    Accessible.onDecreaseAction: nudge(-stepSize)
    Keys.onRightPressed: nudge(stepSize)
    Keys.onLeftPressed: nudge(-stepSize)
    Rectangle {
        anchors { fill: parent; margins: 2 }
        radius: Theme.radiusControl; color: "transparent"
        border.width: 2; border.color: Qt.alpha(Theme.accentSolid, 0.85)
        visible: root.activeFocus
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: drag.pressed || hh.hovered ? 8 : 6
        radius: height / 2
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        color: Theme.surfaceHigh

        Rectangle {
            width: Math.max(height, track.width * root._v)
            height: parent.height
            radius: height / 2
            color: Theme.accentSolid
        }
    }
    Rectangle {
        id: knob
        width: drag.pressed ? 8 : 16; height: drag.pressed ? 22 : 16; radius: width / 2
        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) * root._v
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top; anchors.bottomMargin: Theme.space2
            width: 44; height: 24; radius: Theme.radiusFull
            color: Theme.surfaceBase
            border.width: 1; border.color: Theme.border
            opacity: drag.pressed ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            Txt {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: Math.round(root._v * 100) + "%"
                font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                elide: Text.ElideRight
            }
        }
        color: "white"
        border.width: Theme.isDark ? 0 : 1; border.color: Qt.alpha(Theme.textPrimary, 0.24)
        scale: (drag.pressed || hh.hovered) && root.isActive ? 1.12 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        enabled: root.isActive
        cursorShape: root.isActive ? Qt.PointingHandCursor : Qt.ArrowCursor
        function set(mx) { root.moved(Math.max(0, Math.min(1, mx / width))) }
        onPressed: m => { armed = true; set(m.x) }
        onPositionChanged: m => { if (pressed) set(m.x) }
        property bool armed: false
        hoverEnabled: true
        onExited: armed = false
        onWheel: w => { if (!armed) w.accepted = false }
        StepWheel { enabled: drag.armed; onStep: dir => root.moved(Math.max(0, Math.min(1, root._v + dir * 0.05))) }
    }
    HoverHandler { id: hh; enabled: root.isActive }
}
