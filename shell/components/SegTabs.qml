import QtQuick
import "../theme"

// Pestañas segmentadas unificadas: alto 40px, radio 10px (Theme.radiusControl),
// estados hover/active/focus/disabled y transición fluida 160ms.
Rectangle {
    id: root
    property var model: []
    property int current: 0
    property var dots: []
    signal picked(int index)

    height: Theme.hitSize
    radius: Theme.radiusControl
    color: Theme.surfaceHigh
    border.width: 1; border.color: Theme.border
    opacity: enabled ? 1.0 : 0.42

    readonly property real cell: (width - 6) / Math.max(1, model.length)
    Rectangle {
        visible: root.current >= 0
        x: 3 + root.cell * Math.max(0, root.current); y: 3
        width: root.cell; height: root.height - 6
        radius: Math.max(6, Theme.radiusControl - 2)
        color: Theme.tonalContainer
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }
    Row {
        x: 3; y: 3
        Repeater {
            model: root.model
            Item {
                id: seg
                required property string modelData
                required property int index
                readonly property bool active: root.current === index
                width: root.cell; height: root.height - 6
                Rectangle {
                    anchors.fill: parent; radius: Math.max(6, Theme.radiusControl - 2); color: Theme.hoverTint
                    opacity: area.containsMouse && !seg.active && root.enabled ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    Rectangle {
                        visible: root.dots.length > seg.index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3
                        color: root.dots[seg.index] ? Theme.ok : Theme.textSecondary
                        opacity: root.dots[seg.index] ? 1 : 0.6
                    }
                    Txt {
                        width: implicitWidth
                        text: seg.modelData
                        font.weight: seg.active ? Font.DemiBold : Font.Medium
                        font.pixelSize: Theme.typeXs
                        color: seg.active ? Theme.inkOnTonal : Theme.textSecondary
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }
                }
                MouseArea { id: area; anchors.fill: parent; enabled: root.enabled; hoverEnabled: true; cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.picked(seg.index) }
                KeyArea { enabled: root.enabled; name: seg.modelData; role: Accessible.PageTab; checked: seg.active; radius: Theme.radiusControl - 2; gap: 0; onActivated: root.picked(seg.index) }
            }
        }
    }
}
