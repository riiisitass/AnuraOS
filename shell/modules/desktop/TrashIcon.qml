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
}
