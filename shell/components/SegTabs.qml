import QtQuick
import "../theme"

// Pestañas de un panel: la pastilla del acento se desliza hasta la elegida.
// Con Tab llega el foco a cada una y Enter la abre.
//
//   SegTabs { model: ["Salidas", "Entradas"]; current: tab; onPicked: i => tab = i }
Rectangle {
    id: root
    property var model: []
    property int current: 0
    property var dots: []            // opcional: un punto por pestaña, verde (true) o gris (false)
    signal picked(int index)

    height: 36
    radius: Theme.radiusXs + 2
    color: Theme.surfaceHigh
    border.width: 1; border.color: Theme.borderSpecular

    readonly property real cell: (width - 6) / Math.max(1, model.length)
    Rectangle {
        visible: root.current >= 0
        x: 3 + root.cell * Math.max(0, root.current); y: 3
        width: root.cell; height: root.height - 6
        radius: Theme.radiusXs
        color: Theme.tonalContainer
        Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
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
                    anchors.fill: parent; radius: Theme.radiusXs; color: Theme.hoverTint
                    opacity: area.containsMouse && !seg.active ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    Rectangle {
                        visible: root.dots.length > seg.index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3
                        color: root.dots[seg.index] ? Theme.success : Theme.textSecondary
                        opacity: root.dots[seg.index] ? 1 : 0.6
                    }
                    Txt {
                        width: implicitWidth
                        text: seg.modelData
                        font.weight: Font.Medium
                        font.pixelSize: Theme.labelSize + 1
                        color: seg.active ? Theme.inkOnTonal : Theme.textSecondary
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(seg.index) }
                KeyArea { name: seg.modelData; role: Accessible.PageTab; checked: seg.active; radius: Theme.radiusXs; gap: 0; onActivated: root.picked(seg.index) }
            }
        }
    }
}
