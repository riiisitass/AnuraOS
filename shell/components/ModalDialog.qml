import QtQuick
import "../theme"

// Diálogo / confirmación modal de vidrio unificado (radio 16px, fade + scale 0.98->1, 220ms).
Item {
    id: root
    property bool open: false
    property string title: ""
    property string description: ""
    property string confirmText: "Confirmar"
    property string cancelText: "Cancelar"
    property bool danger: false
    property int dialogWidth: 420
    default property alias body: extra.data
    signal confirmed()
    signal canceled()

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: open ? 1 : 0
    z: 100
    Behavior on opacity { NumberAnimation { duration: Motion.medium; easing.type: Motion.fastEasing } }

    Rectangle {
        anchors.fill: parent
        color: Theme.modalVeil
        MouseArea { anchors.fill: parent; onClicked: root.canceled() }
    }

    GlassPanel {
        anchors.centerIn: parent
        width: Math.min(root.dialogWidth, root.width - Theme.space6 * 2)
        height: col.implicitHeight + Theme.space6 * 2
        radius: Theme.radiusPanel
        tint: Theme.menuGlass
        borderColor: Theme.panelBorder
        blockInput: true
        scale: root.open ? 1 : 0.98
        Behavior on scale { NumberAnimation { duration: Motion.medium; easing.type: Motion.fastEasing } }

        Column {
            id: col
            x: Theme.space6; y: Theme.space6
            width: parent.width - Theme.space6 * 2
            spacing: Theme.space4

            Column {
                width: parent.width
                spacing: Theme.space2
                Txt {
                    width: parent.width
                    text: root.title
                    font.pixelSize: Theme.typeXl
                    font.weight: Font.DemiBold
                }
                Txt {
                    visible: root.description !== ""
                    width: parent.width
                    text: root.description
                    color: Theme.textMuted
                    wrapMode: Text.WordWrap
                    maximumLineCount: 4
                }
            }
            Column {
                id: extra
                width: parent.width
                spacing: Theme.space3
                visible: children.length > 0
            }
            Row {
                anchors.right: parent.right
                spacing: Theme.space2
                GlassButton {
                    text: root.cancelText
                    onClicked: root.canceled()
                }
                GlassButton {
                    text: root.confirmText
                    primary: !root.danger
                    danger: root.danger
                    onClicked: root.confirmed()
                }
            }
        }
    }
}
