import QtQuick
import Quickshell
import "../theme"
import "../services"

// Ventana de app del shell (Personalizar, Store): vidrio con barra de título
// centrada, semáforo a la derecha (verde maximiza, amarillo minimiza no
// existe en Hyprland: oculta; rojo cierra), lateral opcional y contenido.
FloatingWindow {
    id: win

    property string heading: ""
    property int sidebarWidth: 300
    default property alias content: body.data
    property alias sidebar: side.data

    // tamaño del diseño (1680×880 en 1080p) sin pasar bajo la barra ni el dock
    readonly property var scr: Quickshell.screens[0]
    implicitWidth: Math.min(1680, (scr?.width ?? 1920) - 240)
    implicitHeight: Math.min(880, (scr?.height ?? 1080) - (Theme.barMargin + Theme.barHeight) - (Theme.barMargin + Theme.dockHeight) - Theme.space6 * 2)
    visible: false
    color: "transparent"
    title: heading

    function open() { visible = true }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusLg
        // cristal ahumado denso (hay texto encima): gris neutro sobre el blur de la ventana, no azul marino
        color: Prefs.blurWindows ? (Theme.isDark ? Qt.rgba(0.10, 0.11, 0.14, 0.80) : Qt.rgba(0.97, 0.97, 0.99, 0.84))
                                 : Qt.alpha(Theme.glassBase, 0.95)
        border.width: 1
        border.color: Theme.smokeBorder
        clip: true

        // barra de título
        Item {
            id: titleBar
            width: parent.width; height: 56
            Txt { anchors.centerIn: parent; width: implicitWidth; text: win.heading; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
            Row {
                anchors { right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                Repeater {
                    model: [Theme.success, Theme.warning, Theme.error]
                    Rectangle {
                        required property color modelData
                        required property int index
                        width: 14; height: 14; radius: 7; color: modelData
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: win.visible = false }
                    }
                }
            }
        }

        // lateral
        Rectangle {
            id: sideBg
            visible: side.children.length > 0
            y: titleBar.height
            width: win.sidebarWidth; height: parent.height - y
            color: Theme.hoverTint
            Item { id: side; anchors.fill: parent; anchors.margins: Theme.space4 }
        }

        Item {
            id: body
            x: sideBg.visible ? sideBg.width : 0
            y: titleBar.height
            width: parent.width - x; height: parent.height - y
        }
    }
}
