import QtQuick
import "../theme"

// Desplegable unificado (control 40px, radio 10px; menú de vidrio 16px).
Item {
    id: root
    property var model: []
    property int currentIndex: 0
    property string label: ""
    property bool open: false
    signal picked(int index, string value)

    implicitWidth: 220
    implicitHeight: Theme.hitSize
    opacity: enabled ? 1.0 : 0.42
    z: open ? 50 : 0

    readonly property string currentText: (currentIndex >= 0 && currentIndex < model.length) ? String(model[currentIndex]) : ""

    Rectangle {
        id: trigger
        anchors.fill: parent
        radius: Theme.radiusControl
        color: root.open || hover.hovered ? Theme.surfaceHighest : Theme.surfaceHigh
        border.width: root.open || key.activeFocus ? 2 : 1
        border.color: root.open || key.activeFocus ? Theme.accent : Theme.border
        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Txt {
            anchors { left: parent.left; leftMargin: Theme.space3; right: chev.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
            text: root.currentText
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        Icon {
            id: chev
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            themeName: "pan-down-symbolic"
            size: 14
            color: Theme.textMuted
            rotation: root.open ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        }
        HoverHandler { id: hover; enabled: root.enabled; cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: root.enabled; onTapped: root.open = !root.open }
        KeyArea { id: key; enabled: root.enabled; name: root.label || root.currentText; radius: Theme.radiusControl; onActivated: root.open = !root.open }
    }

    GlassPanel {
        visible: opacity > 0.01
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.98
        transformOrigin: Item.Top
        y: root.height + Theme.space1 + (root.open ? 0 : -6)
        width: root.width
        height: menuRows.implicitHeight + Theme.space2 * 2
        radius: Theme.radiusPanel
        tint: Theme.menuGlass
        borderColor: Theme.panelBorder
        blockInput: true
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } }
        Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } }
        Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Motion.fastEasing } }

        MenuRows {
            id: menuRows
            x: Theme.space2; y: Theme.space2
            width: parent.width - Theme.space2 * 2
            items: root.model.map((v, i) => ({
                t: String(v),
                i: i === root.currentIndex ? "object-select-symbolic" : "",
                a: () => { root.currentIndex = i; root.open = false; root.picked(i, String(v)) }
            }))
            onChosen: root.open = false
        }
    }
}
