import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Pestañas «Portapapeles · Emojis» arriba de los dos paneles (Super+V y Super+.): los dos se abren
// en el mismo lugar y del mismo ancho, así que cambiar de pestaña se siente como un solo panel.
// La píldora de la pestaña activa se desliza; también se cambia con Ctrl+Tab.
Item {
    id: root
    property string current: ""        // "clipboard" | "emoji"
    readonly property var items: [["clipboard", "Portapapeles", "edit-paste-symbolic"], ["emoji", "Emojis", "face-smile-symbolic"]]
    width: parent ? parent.width : 380
    height: 36
    function other() { Overlays.open(current === "clipboard" ? "emoji" : "clipboard") }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surfaceHigh
    }
    Rectangle {
        id: pill
        y: 3; height: parent.height - 6
        width: (parent.width - 6) / 2
        // aparece ya en su sitio y se desliza desde la otra mitad (el panel nuevo recién se creó)
        property real target: 3 + (root.current === "emoji" ? width : 0)
        x: target
        radius: height / 2
        color: Theme.tonalContainer
        Component.onCompleted: { x = 3 + (root.current === "emoji" ? 0 : width); slide.start() }
        NumberAnimation { id: slide; target: pill; property: "x"; to: pill.target; duration: Motion.fast * 2; easing.type: Easing.OutCubic }
    }
    Row {
        anchors.fill: parent
        anchors.margins: 3
        Repeater {
            model: root.items
            Item {
                required property var modelData
                readonly property bool on: root.current === modelData[0]
                width: (root.width - 6) / 2; height: parent.height
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData[2]; size: 14; opacity: parent.parent.on ? 1 : 0.7 }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: modelData[1]
                          color: parent.parent.on ? Theme.inkOnTonal : Theme.textSecondary
                          font.weight: parent.parent.on ? Font.DemiBold : Font.Medium; font.pixelSize: Theme.labelSize + 1 }
                }
                HoverHandler { cursorShape: parent.on ? Qt.ArrowCursor : Qt.PointingHandCursor }
                TapHandler { onTapped: if (!parent.on) Overlays.open(modelData[0]) }
            }
        }
    }
}
