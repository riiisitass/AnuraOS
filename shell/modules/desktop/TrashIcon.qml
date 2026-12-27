import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Papelera del escritorio (Figma Frame 6): arriba a la izquierda, bajo la barra.
// Doble clic la abre en Thunar (desde ahí se vacía).
PanelWindow {
    visible: Desk.zenFade > 0.01
    contentItem.opacity: Desk.iconFade
    id: win
    required property var screenRef
    screen: screenRef

    readonly property bool full: Desk.trashFull      // la lee y vigila DesktopIcons

    WlrLayershell.namespace: "anura-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins.top: Theme.barMargin + Theme.barHeight + Theme.space6
    margins.left: Theme.barMargin + Theme.space4
    implicitWidth: 96
    implicitHeight: 96
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: hover.hovered || Desk.trashHot ? Theme.deskHover : "transparent"
        border.width: hover.hovered || Desk.trashHot ? 1 : 0
        border.color: Desk.trashHot ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.deskEdge
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }
    Icon {
        id: can
        anchors.horizontalCenter: parent.horizontalCenter
        y: hover.hovered ? 6 : 8
        Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
        themeName: win.full ? "user-trash-full" : "user-trash"
        size: 48
        // se abre para recibir un ícono arrastrado; al soltar, pulso corto
        property real bump: 1
        scale: (Desk.trashHot ? 1.14 : 1) * bump
        Behavior on scale { SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.005 } }
        SequentialAnimation {
            id: gulp
            NumberAnimation { target: can; property: "bump"; to: 0.86; duration: Motion.press; easing.type: Easing.OutQuad }
            NumberAnimation { target: can; property: "bump"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack }
        }
        Connections { target: Desk; function onTrashDropped() { gulp.restart() } }
    }
    DeskLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 62
        width: parent.width
        text: "Papelera"
        deskX: win.margins.left + x; deskY: win.margins.top + y
    }
    HoverHandler { id: hover }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: Quickshell.execDetached(["thunar", "trash:///"])
    }
    // clic derecho: abrir o vaciar (vaciar pide confirmar con un segundo clic)
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: { tmenu.confirm = false; trows.current = -1; if (win.full) sizeProc.running = true; tmenu.visible = true }
    }
    // cuánto hay dentro: se cuenta al abrir el menú, para saber qué se borra al vaciar
    Process {
        id: sizeProc
        property string info: ""
        command: ["sh", "-c", 'd="${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files"; ls -A "$d" 2>/dev/null | wc -l; du -sb "$d" 2>/dev/null | cut -f1']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n"), n = +l[0] || 0, b = +l[1] || 0
                sizeProc.info = n === 0 ? "" : (n === 1 ? "1 elemento" : n + " elementos") + " · " + (b >= 1e9 ? (b / 1e9).toFixed(1).replace(".", ",") + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " kB")
            }
        }
    }
    PopupWindow {
        id: tmenu
        property bool confirm: false
        anchor.window: win
        anchor.rect.x: 48; anchor.rect.y: 80
        grabFocus: true
        implicitWidth: 240; implicitHeight: trows.y + trows.implicitHeight + Theme.space2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent; elevated: true; radius: Theme.radiusLg
            tint: Theme.menuSmoke
            borderColor: Theme.menuBorder
            Column {
                id: thead
                x: Theme.space2 + Theme.space3; y: Theme.space3; width: parent.width - x * 2
                Txt { width: parent.width; text: "Papelera"; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: !win.full ? "Vacía" : sizeProc.info || "Con archivos"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
            }
            MenuRows {
                id: trows
                x: Theme.space2; y: thead.y + thead.height + Theme.space2; width: parent.width - Theme.space4
                onChosen: tmenu.visible = false
                Keys.onEscapePressed: tmenu.visible = false
                items: win.full ? [
                    { t: "Abrir la papelera", i: "user-trash-symbolic", a: () => Quickshell.execDetached(["thunar", "trash:///"]) },
                    // cada archivo vuelve a su carpeta de origen (la que guarda su .trashinfo)
                    { t: "Restaurar todo", i: "edit-undo-symbolic", a: () => Notifs.run(["anura-papelera", "restaurar"], ["Papelera restaurada", "Los elementos se restauraron", "edit-undo-symbolic"],
                                               ["No se pudieron restaurar todos los elementos", "Los elementos restantes siguen en la papelera"]) },
                    { sep: true },
                    { t: tmenu.confirm ? "Confirmar y vaciar" : "Vaciar la papelera", i: "edit-clear-all-symbolic", danger: true, keep: !tmenu.confirm,
                      a: () => { if (tmenu.confirm) Notifs.emptyTrash(); else tmenu.confirm = true } }
                ] : [{ t: "Abrir la papelera", i: "user-trash-symbolic", a: () => Quickshell.execDetached(["thunar", "trash:///"]) }]
            }
        }
    }
}
