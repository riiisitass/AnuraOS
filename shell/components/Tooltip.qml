import QtQuick
import "../theme"

// Tooltip de vidrio unificado (180ms fade + 6px + scale 0.98->1).
GlassPanel {
    id: root
    property string text: ""
    property bool shown: false

    radius: Theme.radiusControl
    tint: Theme.menuGlass
    borderColor: Theme.panelBorder
    implicitWidth: lbl.implicitWidth + Theme.space3 * 2
    implicitHeight: Math.max(30, lbl.implicitHeight + Theme.space2 * 2)
    visible: opacity > 0.01
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.98
    transform: Translate { y: root.shown ? 0 : 6; Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } } }
    Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } }
    Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } }

    Txt {
        id: lbl
        anchors.centerIn: parent
        width: implicitWidth
        text: root.text
        font.pixelSize: Theme.typeXs
        font.weight: Font.Medium
    }
}
