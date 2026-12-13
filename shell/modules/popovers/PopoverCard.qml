import QtQuick
import "../../theme"
import "../../services"
import "../../components"

// Base de los popovers del sistema: tarjeta anclada arriba a la derecha,
// justo debajo de la barra (barHeight + barMargin + 8), con título y contenido.
OverlayWindow {
    id: pop

    property string title: ""
    property string titleIcon: ""
    property int cardWidth: 320
    property bool centered: false     // bajo la isla central en vez de a la derecha
    default property alias body: column.data

    GlassPanel {
        // cristal ahumado como el resto del escritorio
        tint: Prefs.blurIslands ? Qt.alpha(Theme.glassSmoke, Math.min(1, Theme.glassSmoke.a + 0.06)) : Theme.glassElevated
        borderColor: Theme.smokeBorder
        veil: Prefs.blurIslands
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: pop.cardWidth
        height: column.implicitHeight + Theme.space4 * 2
        x: pop.centered ? (pop.width - width) / 2 : pop.width - width - Theme.barMargin
        y: Theme.barMargin + Theme.barHeight + Theme.space2

        opacity: pop.shown ? 1 : 0
        transformOrigin: pop.centered ? Item.Top : Item.TopRight
        property real s: pop.shown ? 1 : 0.94
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        Column {
            id: column
            x: Theme.space4
            y: Theme.space4
            width: card.width - Theme.space4 * 2
            spacing: Theme.space3

            Row {
                width: parent.width
                height: 24
                spacing: Theme.space2
                visible: pop.title !== ""
                Icon { anchors.verticalCenter: parent.verticalCenter; name: pop.titleIcon; visible: pop.titleIcon !== "" }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 30
                    text: pop.title
                    font.pixelSize: Theme.bodySize + 2
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
