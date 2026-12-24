import QtQuick
import Quickshell.Widgets
import "../theme"
import "../services"

// Insignia de una notificación. Con foto (la de un contacto, una carátula) manda la foto y el ícono de la
// app queda chico en la esquina; sin foto, el ícono sobre el color de acento.
Item {
    id: root
    property string icon: ""         // nombre del tema o ruta
    property string photo: ""        // ruta, file:// o image://
    width: 40; height: 40
    function isPath(s) { return s.startsWith("/") || s.startsWith("file:") || s.startsWith("image:") }
    function url(s) { return s.startsWith("/") ? Paths.url(s) : s }
    readonly property bool hasPhoto: pic.status === Image.Ready

    Rectangle {
        anchors.fill: parent
        visible: !root.hasPhoto
        radius: 11
        color: Theme.accentPurple
        Image {
            anchors.centerIn: parent
            visible: root.isPath(root.icon)
            width: 28; height: 28
            source: visible ? root.url(root.icon) : ""
            sourceSize: Qt.size(56, 56)
            fillMode: Image.PreserveAspectFit
        }
        Icon {
            anchors.centerIn: parent
            visible: !root.isPath(root.icon)
            themeName: root.icon || "preferences-system-notifications-symbolic"
            size: 22; color: "white"
        }
    }
    ClippingRectangle {
        anchors.fill: parent
        visible: root.hasPhoto
        radius: 11
        color: "transparent"
        Image {
            id: pic
            anchors.fill: parent
            source: root.photo ? root.url(root.photo) : ""
            sourceSize: Qt.size(80, 80)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; cache: false
        }
    }
    Icon {
        visible: root.hasPhoto && root.icon !== "" && !root.isPath(root.icon)
        x: parent.width - width + 5; y: parent.height - height + 5
        themeName: root.icon; size: 18
    }
}
