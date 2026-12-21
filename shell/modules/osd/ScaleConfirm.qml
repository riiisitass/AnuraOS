import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Tras cambiar el tamaño de todo: tarjeta centrada (siempre cabe, la pantalla «encoge» con la escala)
// para mantenerlo o volver; sin respuesta, vuelve solo al anterior.
PanelWindow {
    id: win
    visible: Prefs.scaleSecs > 0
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
            Txt { width: parent.width; text: "¿Mantener este tamaño?"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
            Txt {
                width: parent.width
                text: "Vuelve a " + Math.round(Prefs.scalePrev * 100) + " % en " + Prefs.scaleSecs + " s"
                color: Theme.textSecondary; elide: Text.ElideRight
            }
            Row {
                anchors.right: parent.right
                spacing: Theme.space2
                GlassButton { text: "Volver a " + Math.round(Prefs.scalePrev * 100) + " %"; onClicked: Prefs.undoScale() }
                GlassButton { text: "Mantener"; accent: true; onClicked: Prefs.scaleSecs = 0 }
            }
        }
    }
}
