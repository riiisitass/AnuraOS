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
    visible: Prefs.showTrash && Desk.zenFade > 0.01
    contentItem.opacity: Desk.zenFade
    id: win
    required property var screenRef
    screen: screenRef

    readonly property bool full: Desk.trashFull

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

    // estado de la papelera: lo vigila DesktopIcons con inotify; aquí solo lectura inicial
    Component.onCompleted: check.running = true
    Process {
        id: check
        command: ["sh", "-c", 'ls -A "${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files" 2>/dev/null | grep -q .']
        onExited: code => Desk.trashFull = code === 0
    }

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
            NumberAnimation { target: can; property: "bump"; to: 0.86; duration: 120; easing.type: Easing.OutQuad }
            NumberAnimation { target: can; property: "bump"; to: 1; duration: 320; easing.type: Easing.OutBack }
        }
        Connections { target: Desk; function onTrashDropped() { gulp.restart() } }
    }
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 62
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: "Papelera"
        font.pixelSize: Theme.labelSize + 1
        // contraste según el fondo justo debajo de la etiqueta (Wallpaper.lightAt): tinta sobre claro,
        // blanco con sombra suave sobre oscuro
        readonly property bool lit: Wallpaper.lightAt(win.margins.left + x, win.margins.top + y, width, 34)
        color: lit ? Theme.ink : "#FFFFFF"
        font.weight: lit ? Font.DemiBold : Font.Medium
        style: Text.Raised
        styleColor: lit ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)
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
        implicitWidth: 240; implicitHeight: 3 * 38 + Theme.space2 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent; elevated: true; radius: Theme.radiusLg
            tint: Theme.menuSmoke
            borderColor: Theme.menuBorder
            Column {
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                Repeater {
                    model: [
                        { t: "Abrir la papelera", i: "user-trash-symbolic", d: false },
                        { t: "Restaurar todo", i: "edit-undo-symbolic", d: false, r: true },
                        { t: tmenu.confirm ? "¿Seguro? Clic para vaciar" : "Vaciar la papelera", i: "edit-clear-all-symbolic", d: true }
                    ]
                    Rectangle {
                        required property var modelData
                        width: parent.width; height: 38; radius: Theme.radiusMd
                        opacity: (modelData.d || modelData.r) && !win.full ? 0.45 : 1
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
                                if (parent.modelData.r) {
                                    if (!win.full) return
                                    tmenu.visible = false
                                    // cada archivo vuelve a su carpeta de origen (la que guarda su .trashinfo)
                                    Quickshell.execDetached(["python3", "-c", "import os,glob,shutil,urllib.parse as u\nt=os.path.join(os.environ.get('XDG_DATA_HOME',os.path.expanduser('~/.local/share')),'Trash')\nfor i in glob.glob(t+'/info/*.trashinfo'):\n p=[l[5:].strip() for l in open(i) if l.startswith('Path=')]\n f=t+'/files/'+os.path.basename(i)[:-10]\n if p and os.path.lexists(f):\n  d=u.unquote(p[0]);os.makedirs(os.path.dirname(d),exist_ok=True)\n  if not os.path.lexists(d): shutil.move(f,d);os.remove(i)"])
                                    Notifs.toast("Papelera restaurada", "Todo volvió a su lugar", "edit-undo-symbolic")
                                }
                                else if (!parent.modelData.d) { tmenu.visible = false; Quickshell.execDetached(["thunar", "trash:///"]) }
                                else if (!win.full) return
                                else if (!tmenu.confirm) tmenu.confirm = true
                                else {
                                    tmenu.visible = false
                                    Quickshell.execDetached(["sh", "-c", 't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"; rm -rf -- "$t"/files/* "$t"/files/.[!.]* "$t"/info/*.trashinfo 2>/dev/null; true'])
                                    Notifs.cue("trash-empty")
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
