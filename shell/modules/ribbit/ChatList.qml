import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Conversaciones guardadas, encima del chat: tocar una la abre y se puede seguir desde ahí.
Rectangle {
    id: root
    signal done()
    color: Theme.isDark ? "#0F1726" : "#EDF2FA"
    radius: Theme.radiusMd
    Txt { id: h; x: Theme.space3; y: Theme.space3; width: parent.width - x * 2; text: "Conversaciones"; font.weight: Font.DemiBold }
    Txt {
        id: sub
        x: Theme.space3; anchors.top: h.bottom; anchors.topMargin: 2
        width: parent.width - x * 2; wrapMode: Text.WordWrap; maximumLineCount: 2
        text: !Prefs.ribbitHistory ? "El historial está desactivado. Actívalo en Personalizar › Ribbit." : Chats.list.length ? "Se guardan solo en este equipo." : "Tus conversaciones aparecerán aquí. Se guardan solo en este equipo."
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize
    }
    ListView {
        anchors { left: parent.left; right: parent.right; top: sub.bottom; bottom: parent.bottom; margins: Theme.space2; topMargin: Theme.space3 }
        clip: true; spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: Chats.list; objectProp: "id" }
        remove: ListRemove {}
        displaced: ListMove { settle: false }
        delegate: Rectangle {
            id: row
            required property var modelData
            width: ListView.view.width; height: 48; opacity: Ribbit.busy ? 0.5 : 1; radius: Theme.radiusXs + 4
            color: rh.hovered ? Theme.hoverTint : modelData.id === Chats.current ? Theme.tonalContainer : "transparent"
            Column {
                anchors { left: parent.left; leftMargin: Theme.space3; right: del.left; verticalCenter: parent.verticalCenter }
                Txt { width: parent.width; text: row.modelData.title; textFormat: Text.PlainText }
                Txt { width: parent.width; text: Chats.when(row.modelData.at); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            }
            HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: !Ribbit.busy; onTapped: { Chats.open(row.modelData.id); root.done() } }
            IslandButton {
                id: del
                anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                opacity: rh.hovered ? 1 : 0
                label: "Borrar esta conversación"
                onClicked: Chats.remove(row.modelData.id)
                Icon { name: "close"; size: 14 }
            }
        }
    }
}
