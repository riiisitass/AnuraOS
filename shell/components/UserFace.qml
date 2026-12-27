import QtQuick
import Quickshell.Widgets
import "../theme"
import "../services"

// Quién usa el equipo: su foto en círculo o, si no eligió una, el símbolo de AnuraOS.
// `onPhoto`: va suelta sobre el fondo de pantalla (bloqueo), con vidrio claro en vez del color de acento.
Item {
    id: root
    property int size: 36
    property bool onPhoto: false
    readonly property bool ready: img.status === Image.Ready
    width: size; height: size
    Rectangle {
        anchors.fill: parent; radius: width / 2
        visible: !root.ready
        color: root.onPhoto ? Qt.rgba(1, 1, 1, Theme.isDark ? 0.14 : 0.26) : Theme.accentSolid
        AnuraLogo { anchors.centerIn: parent; size: Math.round(root.size * 0.6); onAccent: true }
    }
    ClippingRectangle {
        anchors.fill: parent; radius: width / 2
        visible: root.ready
        color: "transparent"
        Image {
            id: img
            anchors.fill: parent
            source: Profile.photo ? Paths.url(Profile.photo) : ""
            sourceSize: Qt.size(root.size * 2, root.size * 2)
            fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true
        }
    }
    Rectangle { anchors.fill: parent; radius: width / 2; visible: root.ready && root.onPhoto; color: "transparent"; border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.7) }
}
