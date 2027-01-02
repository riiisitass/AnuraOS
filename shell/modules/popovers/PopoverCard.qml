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
    property string actionText: ""     // enlace opcional a la derecha del título
    signal action()
    property int cardWidth: 320
    property bool centered: false     // bajo la isla central en vez de a la derecha
    property Component backdrop: null  // fondo propio detrás del contenido (los colores de una carátula)
    default property alias body: column.data

    GlassPanel {
        // cristal ahumado como el resto del escritorio
        tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
        borderColor: Theme.panelBorder
        veil: Prefs.blurIslands
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: pop.cardWidth
        height: column.implicitHeight + Theme.space4 * 2
        // cuando cambia el contenido (lista de redes, dispositivos) crece suave en vez de saltar
        Behavior on height { enabled: pop.shown; NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        x: pop.centered ? (pop.width - width) / 2 : pop.width - width - Theme.barMargin
        y: Theme.barMargin + Theme.barHeight + Theme.space2 + (pop.shown ? 0 : -6)

        opacity: pop.shown ? 1 : 0
        transformOrigin: pop.centered ? Item.Top : Item.TopRight
        property real s: pop.shown ? 1 : 0.98
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on s { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        Loader { anchors.fill: parent; sourceComponent: pop.backdrop }

        // mientras la tarjeta crece, lo de abajo no asoma fuera de ella
        Item {
            anchors.fill: parent
            clip: height < column.implicitHeight + Theme.space4 * 2 - 0.5
            Column {
                id: column
                x: Theme.space4
                y: Theme.space4
                width: card.width - Theme.space4 * 2
                spacing: Theme.space3

                Item {
                    width: parent.width
                    height: 24
                    visible: pop.title !== ""
                    Row {
                        anchors.fill: parent
                        spacing: Theme.space2
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: pop.titleIcon; visible: pop.titleIcon !== "" }
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 30 - (act.visible ? act.width + Theme.space2 : 0)
                            text: pop.title
                            font.pixelSize: Theme.bodySize + 2
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }
                    Txt {
                        id: act
                        visible: pop.actionText !== ""
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: implicitWidth
                        text: pop.actionText; color: Theme.accentPurple; font.weight: Font.Medium
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: pop.action() }
                    }
                }
            }
        }
    }
}
