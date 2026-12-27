import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Tras cambiar el tamaño de todo, la resolución o los Hz: tarjeta centrada (siempre cabe, la pantalla «encoge» con la escala)
// para mantenerlo o volver; sin respuesta, vuelve solo al anterior.
PanelWindow {
    id: win
    readonly property bool mode: Monitors.secs > 0
    readonly property string old: mode ? Monitors.prevText : Math.round(Prefs.scalePrev * 100) + " %"
    visible: Prefs.scaleSecs > 0 || mode
    color: "transparent"
    WlrLayershell.namespace: "anura-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 360
    implicitHeight: 132

    // entra como los popovers: opacidad rápida + escala con resorte (fuera del MultiEffect)
    onVisibleChanged: card.s = visible ? 1 : 0.94
    Component.onCompleted: card.s = visible ? 1 : 0.94

    GlassPanel {
        id: card
        anchors.fill: parent
        property real s: 0.94
        scale: s
        opacity: s > 0.94 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
        tint: Theme.menuSmoke
        borderColor: Theme.menuBorder
        radius: Theme.radiusLg
        Column {
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            spacing: Theme.space3
            Txt { width: parent.width; text: win.mode ? "¿Quieres conservar esta configuración?" : "¿Quieres conservar este tamaño?"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
            Txt {
                width: parent.width
                text: "Vuelve a " + win.old + " en " + (win.mode ? Monitors.secs : Prefs.scaleSecs) + " s"
                color: Theme.textSecondary; elide: Text.ElideRight
            }
            Row {
                anchors.right: parent.right
                spacing: Theme.space2
                GlassButton { text: win.mode ? "Volver" : "Volver a " + win.old; onClicked: win.mode ? Monitors.undo() : Prefs.undoScale() }
                GlassButton { text: "Mantener"; accent: true; onClicked: win.mode ? Monitors.keep() : Prefs.scaleSecs = 0 }
            }
        }
    }
}
