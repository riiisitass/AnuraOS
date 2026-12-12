import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Volumen general (PipeWire en tiempo real), silencio y salida de audio.
PopoverCard {
    id: pop
    name: "volume"
    title: "Sonido"

    // Volumen
    Row {
        width: parent.width
        height: 36
        spacing: Theme.space2

        IslandButton {
            anchors.verticalCenter: parent.verticalCenter
            onClicked: SystemStatus.toggleMute()
            Icon {
                name: SystemStatus.muted || SystemStatus.volume === 0 ? "volume-off"
                    : SystemStatus.volume < 0.5 ? "volume-low" : "volume"
            }
        }
        QSlider {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 36 - 44 - Theme.space2 * 2
            value: SystemStatus.volume
            enabled_: !SystemStatus.muted
            onMoved: v => SystemStatus.setVolume(v)
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignRight
            text: SystemStatus.muted ? "Mudo" : Math.round(SystemStatus.volume * 100) + "%"
            font.features: { "tnum": 1 }
            color: Theme.textSecondary
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.borderSpecular }

    Txt { width: parent.width; text: "SALIDA"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; color: Theme.textSecondary; font.letterSpacing: 0.6 }

    Repeater {
        model: SystemStatus.sinks
        Item {
            id: sinkRow
            required property var modelData
            readonly property bool active: SystemStatus.defaultSink === modelData
            width: pop.cardWidth - Theme.space4 * 2
            height: 40

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: sinkRow.active ? Qt.alpha(Theme.accentPurple, 0.20) : sh.hovered ? Theme.hoverTint : "transparent"
                border.width: sinkRow.active ? 1 : 0
                border.color: Qt.alpha(Theme.accentPurple, 0.5)
                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            }
            Icon {
                id: si
                anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                name: /head|auric|bluez/i.test(sinkRow.modelData.name + SystemStatus.sinkName(sinkRow.modelData)) ? "headphones" : "speaker"
            }
            Txt {
                anchors { left: si.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                text: SystemStatus.sinkName(sinkRow.modelData)
                font.weight: sinkRow.active ? Font.DemiBold : Font.Normal
            }
            HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: SystemStatus.setSink(sinkRow.modelData) }
        }
    }
    Txt {
        width: parent.width
        visible: SystemStatus.sinks.length === 0
        text: "No hay salidas de audio"
        color: Theme.textSecondary
    }
}
