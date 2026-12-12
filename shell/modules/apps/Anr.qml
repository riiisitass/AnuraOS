import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// «La aplicación no responde» (Figma Frame 27): tarjeta abajo a la derecha
// con Esperar y Forzar cierre. scripts/ranitax-anr la abre cuando una ventana
// deja de responder a Hyprland; a mano: qs … ipc call anr warn "Nombre" pid
PanelWindow {
    id: win
    property string app: ""
    property int pid: 0
    property bool shown: false
    function show(a, p) { app = a; pid = p; shown = true }

    WlrLayershell.namespace: "ranitax-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { right: true; bottom: true }
    margins { right: Theme.space6; bottom: Theme.barMargin + Theme.dockHeight + Theme.space6 }
    implicitWidth: 400; implicitHeight: 200
    color: "transparent"
    visible: shown || card.opacity > 0.01

    GlassPanel {
        id: card
        anchors.fill: parent
        implicitWidth: 0; implicitHeight: 0
        elevated: true
        radius: Theme.radiusLg
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Column {
            x: Theme.space6; y: Theme.space6; width: parent.width - Theme.space6 * 2
            spacing: Theme.space3
            Row {
                spacing: Theme.space3
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "dialog-warning-symbolic"; size: 20; color: Theme.warning }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "La aplicación no responde"; font.weight: Font.Bold; font.pixelSize: Theme.bodySize + 3 }
            }
            Txt {
                width: parent.width
                text: "«" + win.app + "» dejó de responder. Puedes esperar o forzar su cierre."
                color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
            }
        }
        Row {
            anchors { bottom: parent.bottom; bottomMargin: Theme.space6; horizontalCenter: parent.horizontalCenter }
            spacing: Theme.space2
            GlassButton { width: 170; height: 42; radius: Theme.radiusXs + 2; text: "Esperar"; onClicked: win.shown = false }
            GlassButton {
                width: 170; height: 42; radius: Theme.radiusXs + 2; danger: true; text: "Forzar cierre"
                onClicked: { if (win.pid > 0) Quickshell.execDetached(["kill", "-9", String(win.pid)]); win.shown = false }
            }
        }
    }
}
