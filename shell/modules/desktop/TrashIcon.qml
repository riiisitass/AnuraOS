import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Papelera del escritorio (Figma Frame 6): arriba a la izquierda, bajo la barra.
// Doble clic la abre en Thunar (desde ahí se vacía).
PanelWindow {
    visible: Prefs.showTrash
    id: win
    required property var screenRef
    screen: screenRef

    readonly property bool full: Desk.trashFull

    WlrLayershell.namespace: "ranitax-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins.top: Theme.barMargin + Theme.barHeight + Theme.space6
    margins.left: Theme.barMargin + Theme.space4
    implicitWidth: 96
    implicitHeight: 96
    color: "transparent"

    // estado de la papelera: lo vigila DesktopIcons con inotify (sin sondeo cada 5 s)
    Timer { interval: 30000; repeat: true; running: true; triggeredOnStart: true; onTriggered: check.running = true }
    Process {
        id: check
        command: ["sh", "-c", 'ls -A "${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files" 2>/dev/null | grep -q .']
        onExited: code => Desk.trashFull = code === 0
    }

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: hover.hovered ? Theme.hoverTint : "transparent"
        border.width: hover.hovered ? 1 : 0
        border.color: Theme.borderSpecular
    }
    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        themeName: win.full ? "user-trash-full" : "user-trash"
        size: 48
    }
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 62
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: "Papelera"
        font.pixelSize: Theme.labelSize + 1
        font.weight: Font.Medium
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.45)
    }
    HoverHandler { id: hover }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: Quickshell.execDetached(["thunar", "trash:///"])
    }
    // clic derecho: abrir o vaciar (vaciar pide confirmar con un segundo clic)
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: { tmenu.confirm = false; tmenu.visible = true }
    }
    PopupWindow {
        id: tmenu
        property bool confirm: false
        anchor.window: win
        anchor.rect.x: 48; anchor.rect.y: 80
        grabFocus: true
        implicitWidth: 240; implicitHeight: 2 * 38 + Theme.space2 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent; elevated: true; radius: Theme.radiusLg
            tint: Qt.alpha(Theme.glassBase, 0.92)
            Column {
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                Repeater {
                    model: [
                        { t: "Abrir la papelera", i: "user-trash-symbolic", d: false },
                        { t: tmenu.confirm ? "¿Seguro? Clic para vaciar" : "Vaciar la papelera", i: "edit-clear-all-symbolic", d: true }
                    ]
                    Rectangle {
                        required property var modelData
                        width: parent.width; height: 38; radius: Theme.radiusMd
                        opacity: modelData.d && !win.full ? 0.45 : 1
                        color: th.hovered ? Theme.hoverTint : "transparent"
                        Row {
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.d ? Theme.error : Theme.textPrimary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 180; text: modelData.t; elide: Text.ElideRight; color: modelData.d ? Theme.error : Theme.textPrimary }
                        }
                        HoverHandler { id: th }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!parent.modelData.d) { tmenu.visible = false; Quickshell.execDetached(["thunar", "trash:///"]) }
                                else if (!win.full) return
                                else if (!tmenu.confirm) tmenu.confirm = true
                                else {
                                    tmenu.visible = false
                                    Quickshell.execDetached(["sh", "-c", 't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"; rm -rf -- "$t"/files/* "$t"/files/.[!.]* "$t"/info/*.trashinfo 2>/dev/null; true'])
                                    Notifs.toast("Papelera vacía", "Se borró todo de forma definitiva", "user-trash-symbolic")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
