import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// «La aplicación no responde» (Figma Frame 27): tarjeta abajo a la derecha
// con Esperar y Forzar cierre. «anura-ventana vigilar» la abre cuando una ventana
// deja de responder a Hyprland; a mano: qs … ipc call anr warn "Nombre" pid
PanelWindow {
    id: win
    property string app: ""
    property int pid: 0
    property bool shown: false
    property int secs: 0
    // la clase de la ventana («org.gnome.Papers») pasa al nombre de la app («Papers»)
    function show(a, p) { app = AppNames.label(DesktopEntries.heuristicLookup(a)) || a; pid = p; secs = 6; shown = true }
    function clear(p) { if (p === pid) shown = false }
    // cuánto lleva sin responder, para decidir con datos
    Timer { running: win.shown; interval: 1000; repeat: true; onTriggered: win.secs++ }

    WlrLayershell.namespace: "anura-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { right: true; bottom: true }
    margins { right: Theme.space6; bottom: Theme.barMargin + Theme.dockHeight + Theme.space6 }
    implicitWidth: 400; implicitHeight: 224
    color: "transparent"
    visible: shown || card.opacity > 0.01

    GlassPanel {
        id: card
        anchors.fill: parent
        implicitWidth: 0; implicitHeight: 0
        elevated: true
        radius: Theme.radiusLg
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.98
        Behavior on opacity { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        Column {
            x: Theme.space6; y: Theme.space6; width: parent.width - Theme.space6 * 2
            spacing: Theme.space3
            Row {
                spacing: Theme.space3
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "dialog-warning-symbolic"; size: 20; color: Theme.warning }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, card.width - Theme.space6 * 2 - 20 - Theme.space3); text: "«" + win.app + "» no responde"; font.weight: Font.Bold; font.pixelSize: Theme.bodySize + 3 }
            }
            Txt {
                width: parent.width
                text: "Es posible que la app esté ocupada. Si fuerzas el cierre, perderás los cambios sin guardar."
                color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
            }
            Row {
                spacing: Theme.space2
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: Theme.warning
                    SequentialAnimation on opacity { running: win.shown; loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: Motion.pulse } NumberAnimation { to: 1; duration: Motion.pulse } } }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                    text: "No responde desde hace " + (win.secs < 60 ? win.secs + " s" : Math.floor(win.secs / 60) + " min " + (win.secs % 60) + " s")
                    color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                }
            }
        }
        Row {
            anchors { bottom: parent.bottom; bottomMargin: Theme.space6; horizontalCenter: parent.horizontalCenter }
            spacing: Theme.space2
            GlassButton { width: 170; height: Theme.hitSize; radius: Theme.radiusControl; text: "Esperar"; onClicked: win.shown = false }
            GlassButton {
                width: 170; height: Theme.hitSize; radius: Theme.radiusControl; danger: true; text: "Forzar cierre"
                onClicked: { if (win.pid > 0) Quickshell.execDetached(["kill", "-9", String(win.pid)]); win.shown = false }
            }
        }
    }
}
