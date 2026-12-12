import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Centro de notificaciones: avisos recientes, «Limpiar todo» y estado vacío.
PopoverCard {
    id: pop
    name: "notifications"
    title: "Notificaciones"
    cardWidth: 360

    // Estado vacío
    Column {
        width: parent.width
        visible: Notifs.count === 0
        spacing: Theme.space2
        topPadding: Theme.space4
        bottomPadding: Theme.space4
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "bell"; size: 36; color: Theme.textSecondary }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Sin notificaciones nuevas"; font.weight: Font.Medium }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Aquí verás los avisos de tus apps"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
    }

    // Lista
    ListView {
        id: list
        width: parent.width
        height: Math.min(contentHeight, 380)
        visible: Notifs.count > 0
        clip: true
        spacing: Theme.space2
        boundsBehavior: Flickable.StopAtBounds
        model: Notifs.list.slice().reverse()

        delegate: Item {
            id: n
            required property var modelData
            width: list.width
            height: body.implicitHeight + Theme.space3 * 2

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: Theme.hoverTint
                border.width: 1
                border.color: Theme.borderSpecular
            }
            Icon {
                id: ni
                x: Theme.space3; y: Theme.space3
                themeName: n.modelData.appIcon || "preferences-system-notifications-symbolic"
                size: 28
            }
            Column {
                id: body
                anchors { left: ni.right; leftMargin: Theme.space3; right: close.left; rightMargin: Theme.space2; top: parent.top; topMargin: Theme.space3 }
                spacing: 2
                Txt { width: parent.width; text: n.modelData.appName || "Aviso"; font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
                Txt { width: parent.width; text: n.modelData.summary; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width
                    visible: text !== ""
                    text: n.modelData.body
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    color: Theme.textSecondary
                }
            }
            IslandButton {
                id: close
                anchors { right: parent.right; rightMargin: Theme.space1; top: parent.top; topMargin: Theme.space1 }
                onClicked: Notifs.dismiss(n.modelData)
                Icon { name: "close"; size: 14 }
            }
        }
    }

    GlassButton {
        anchors.right: parent.right
        visible: Notifs.count > 0
        text: "Limpiar todo"
        icon: "clear"
        onClicked: Notifs.clearAll()
    }
}
