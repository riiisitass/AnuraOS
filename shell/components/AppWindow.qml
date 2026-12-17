import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../theme"
import "../services"

// Ventana de app del shell (Personalizar, Store): vidrio con barra de título
// centrada, semáforo a la derecha (amarillo oculta, verde maximiza, rojo cierra),
// lateral opcional y contenido.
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

    GlassPanel {
        anchors.fill: parent
        elevated: true
        radius: Theme.radiusXl
        // cristal ahumado denso (hay texto encima): gris neutro sobre el blur de la ventana
        tint: Prefs.blurWindows ? (Theme.isDark ? Qt.rgba(0.10, 0.11, 0.14, 0.80) : Qt.rgba(0.97, 0.97, 0.99, 0.86))
                                 : Qt.alpha(Theme.glassBase, 0.95)
        borderColor: Theme.smokeBorder
        veil: Prefs.blurWindows

        // barra de título
        Item {
            id: titleBar
            width: parent.width; height: 56
            Txt { anchors.centerIn: parent; width: implicitWidth; text: win.heading; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
            Row {
                id: lights
                anchors { right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                HoverHandler { id: rowHover }
                Repeater {
                    model: [
                        { c: "#FEBC2E", g: "−", act: "min" },
                        { c: "#28C840", g: "+", act: "max" },
                        { c: "#FF5F57", g: "×", act: "close" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: 14; height: 14; radius: 7; color: modelData.c
                        border.width: 0.5; border.color: Qt.rgba(0, 0, 0, 0.22)
                        Txt {
                            anchors.centerIn: parent
                            width: implicitWidth
                            text: modelData.g
                            font.pixelSize: 10; font.weight: Font.Bold
                            color: Qt.rgba(0, 0, 0, 0.7)
                            opacity: rowHover.hovered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (parent.modelData.act === "max") Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = 'maximized' })")
                                else win.visible = false
                            }
                        }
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
            bottomLeftRadius: Theme.radiusXl - 1
            Item { id: side; anchors.fill: parent; anchors.margins: Theme.space4 }
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: Theme.space4 }
                width: 1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.2; color: Theme.innerBorder }
                    GradientStop { position: 0.8; color: Theme.innerBorder }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        Item {
            id: body
            x: sideBg.visible ? sideBg.width : 0
            y: titleBar.height
            width: parent.width - x; height: parent.height - y
        }
    }
}
