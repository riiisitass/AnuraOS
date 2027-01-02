import QtQuick
import "../theme"

// Campo de texto unificado: etiqueta superior opcional, ícono, limpiar, foco, error y disabled.
Column {
    id: root
    property string label: ""
    property string placeholder: ""
    property alias text: input.text
    property string icon: ""
    property string errorText: ""
    property bool clearable: true
    property alias echoMode: input.echoMode
    signal accepted()
    signal edited(string value)
    function forceInputFocus() { input.forceActiveFocus() }

    spacing: Theme.space1 + 2
    width: 260
    opacity: enabled ? 1.0 : 0.42

    Txt {
        visible: root.label !== ""
        width: root.width
        text: root.label
        font.pixelSize: Theme.typeXs
        font.weight: Font.Medium
        color: Theme.textMuted
    }

    Rectangle {
        width: root.width
        height: Theme.hitSize
        radius: Theme.radiusControl
        color: input.activeFocus ? Theme.surfaceHighest : Theme.surfaceHigh
        border.width: input.activeFocus || root.errorText !== "" ? 2 : 1
        border.color: root.errorText !== "" ? Theme.danger
                    : input.activeFocus ? Theme.accent
                    : hover.hovered && root.enabled ? Theme.separator : Theme.border
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Icon {
            id: leftIc
            visible: root.icon !== ""
            x: Theme.space3
            anchors.verticalCenter: parent.verticalCenter
            themeName: root.icon
            size: 16
            color: Theme.textMuted
        }
        TextInput {
            id: input
            anchors {
                left: leftIc.visible ? leftIc.right : parent.left
                leftMargin: Theme.space3
                right: clearBtn.visible ? clearBtn.left : parent.right
                rightMargin: Theme.space3
                verticalCenter: parent.verticalCenter
            }
            enabled: root.enabled
            color: Theme.textPrimary
            selectionColor: Qt.alpha(Theme.accent, 0.35)
            font.family: Theme.fontUi
            font.pixelSize: Theme.bodySize
            clip: true
            activeFocusOnTab: root.enabled
            Accessible.name: root.label || root.placeholder
            onTextEdited: root.edited(text)
            onAccepted: root.accepted()
            Txt {
                anchors.fill: parent
                visible: input.text === ""
                text: root.placeholder
                color: Theme.textMuted
                font.pixelSize: Theme.bodySize
            }
        }
        Item {
            id: clearBtn
            visible: root.clearable && input.text !== "" && root.enabled
            anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
            width: 32; height: 32
            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Theme.textMuted }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { input.text = ""; root.edited(""); input.forceActiveFocus() } }
        }
        HoverHandler { id: hover; enabled: root.enabled }
    }

    Txt {
        visible: root.errorText !== ""
        width: root.width
        text: root.errorText
        font.pixelSize: Theme.typeXs
        color: Theme.errorInk
    }
}
