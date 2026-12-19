import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../theme"
import "../services"

// Ventana de app del shell (Personalizar, Store): vidrio con barra de título
// centrada, botones sobrios − □ × (respetando Prefs.windowButtons),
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
                id: winBtns
                readonly property bool onRight: Prefs.windowButtons === "derecha"
                anchors {
                    right: onRight ? parent.right : undefined
                    left: onRight ? undefined : parent.left
                    rightMargin: Theme.space4
                    leftMargin: Theme.space4
                    verticalCenter: parent.verticalCenter
                }
                spacing: Theme.space2
                Repeater {
                    model: winBtns.onRight
                        ? [
                            { i: "window-minimize-symbolic", act: "min", danger: false },
                            { i: "window-maximize-symbolic", act: "max", danger: false },
                            { i: "window-close-symbolic",    act: "close", danger: true }
                        ]
                        : [
                            { i: "window-close-symbolic",    act: "close", danger: true },
                            { i: "window-maximize-symbolic", act: "max", danger: false },
                            { i: "window-minimize-symbolic", act: "min", danger: false }
                        ]
                    Rectangle {
                        required property var modelData
                        width: 28; height: 28; radius: 14
                        color: modelData.danger && btnMa.containsMouse
                            ? Qt.alpha(Theme.error, 0.22)
                            : (btnMa.containsMouse ? Theme.pressTint : Theme.hoverTint)
                        border.width: 1
                        border.color: modelData.danger && btnMa.containsMouse
                            ? Qt.alpha(Theme.error, 0.55)
                            : Theme.innerBorder
                        Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        Behavior on border.color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        Icon {
                            anchors.centerIn: parent
                            themeName: parent.modelData.i
                            size: 13
                            color: parent.modelData.danger && btnMa.containsMouse ? Theme.error : Theme.textPrimary
                        }
                        MouseArea {
                            id: btnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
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
