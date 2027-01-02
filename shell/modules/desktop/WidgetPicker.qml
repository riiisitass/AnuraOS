import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Selector de widgets (Figma Frame 7): tarjeta con miniaturas; clic agrega o
// quita el widget del escritorio. Al agregar el Reloj ofrece ocultar el reloj
// de la Isla Dinámica para no tener dos.
OverlayWindow {
    id: win
    name: "widgets"

    property bool askClock: false
    onOpenChanged: if (!open) askClock = false

    function pick(id) {
        if (Desk.has(id)) { Desk.takeOff(id); return }      // con «Deshacer»: vuelve a su lugar
        Desk.toggle(id)
        added(id)
    }
    function added(id) { if (id === "clock" && !Desk.hideIslandClock) askClock = true }

    // arrastrar una tarjeta: la galería se aparta y el widget, a su tamaño, sigue al puntero
    property string held: ""
    property point at
    readonly property var heldSize: held === "" ? { w: 0, h: 0 } : Desk.sizeOf(held, true)
    function drop(x, y) {
        const id = held
        held = ""
        if (id === "") return
        Desk.placeAt(id, Math.max(Desk.leftLimit, x - Desk.sizeOf(id, true).w / 2), Math.max(Desk.origin.y, y - 40))
        added(id)
    }
    Rectangle {
        visible: win.held !== ""
        x: win.at.x - width / 2; y: win.at.y - 40; z: 5
        width: win.heldSize.w; height: win.heldSize.h; radius: Theme.radiusLg
        color: Qt.alpha(Theme.accentPurple, 0.22); border.width: 2; border.color: Theme.accentPurple
        WidgetThumb { anchors.centerIn: parent; kind: win.held; scale: Math.min(2, parent.width / 170, parent.height / 80); visible: win.held !== "" }
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        // menú sobre widgets y ventanas: vidrio más denso para que el texto de abajo no compita
        tint: Theme.menuGlass
        borderColor: Theme.menuBorder
        radius: Theme.radiusLg
        width: 760
        height: more.y + more.height + Theme.space4
        x: Math.min(Desk.menuAt.x + 300, win.width - width - Theme.barMargin)
        y: Math.max(win.topZone + Theme.space4, Math.min(Desk.menuAt.y, win.height - win.bottomZone - height - Theme.space4))
        opacity: !win.shown ? 0 : win.held !== "" ? 0.12 : 1
        property real s: win.shown ? 1 : 0.98
        scale: s
        transform: Translate { y: win.shown ? 0 : 6; Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } } }
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on s { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        Txt { x: Theme.space6; y: Theme.space6; width: 300; text: "Widgets"; font.pixelSize: Theme.bodySize + 5; font.weight: Font.DemiBold }
        Txt {
            anchors.right: parent.right
            anchors.rightMargin: Theme.space6
            y: Theme.space6 + 4
            width: implicitWidth
            text: "Selecciona un widget para agregarlo o arrástralo a su ubicación"
            color: Theme.textSecondary
            font.pixelSize: Theme.labelSize
        }

        Grid {
            id: grid
            x: Theme.space6; y: 64
            columns: 4
            spacing: Theme.space3
            // en pantallas bajas las tarjetas se acortan para que quepa todo
            readonly property real ch: Math.max(144, Math.min(164, (win.height - win.topZone - win.bottomZone - Theme.space4 * 2 - 64 - 36 - Theme.space3 * 3 - Theme.space4) / 3))
            readonly property real cw: (card.width - Theme.space6 * 2 - spacing * 3) / 4
            Repeater {
                model: Desk.catalog
                WidgetTile {
                    id: tile
                    required property var modelData
                    required property int index
                    info: modelData; loose: true
                    width: grid.cw; height: grid.ch
                    // entran en fila
                    property real come: Prefs.calm || win.shown ? 1 : 0
                    Behavior on come { SequentialAnimation { PauseAnimation { duration: win.shown ? tile.index * 18 : 0 } NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } } }
                    opacity: come
                    transform: Translate { y: (1 - tile.come) * Theme.space3 }
                    onPicked: win.pick(info.id)
                    onDragBegan: win.held = info.id
                    onDragMoved: (x, y) => win.at = Qt.point(x, y)
                    onDropped: (x, y) => win.drop(x, y)
                    onDragLost: win.held = ""
                }
            }
        }
        Txt {
            x: Theme.space6; anchors.verticalCenter: more.verticalCenter; width: 300; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
            text: Desk.widgets.length === 0 ? "No hay widgets en el escritorio" : Desk.widgets.length === 1 ? "1 en tu escritorio" : Desk.widgets.length + " en tu escritorio"
        }
        Row {
            id: more
            anchors { right: parent.right; rightMargin: Theme.space6 }
            y: grid.y + grid.height + Theme.space3
            spacing: Theme.space2
            GlassButton { text: "Ordenar"; themeIcon: "view-grid-symbolic"; enabled: Desk.widgets.length > 1; opacity: enabled ? 1 : 0.5; onClicked: Desk.tidy() }
            GlassButton { text: "Conjuntos y diseño"; themeIcon: "preferences-system-symbolic"; onClicked: Overlays.app("personalizar", "widgets") }
        }
    }

    // ¿Ocultar el reloj superior?
    GlassPanel {
        visible: win.askClock
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: 520; height: 140
        // pegada al selector (arriba si cabe, si no abajo), nunca encima de él
        x: Math.max(Theme.space4, Math.min(win.width - width - Theme.space4, card.x + (card.width - width) / 2))
        y: card.y - win.topZone > height + Theme.space6 ? card.y - height - Theme.space3 : card.y + card.height + Theme.space3
        Rectangle {
            x: Theme.space6; y: Theme.space6
            width: 44; height: 44; radius: 12
            color: Theme.accentPurple
            Icon { anchors.centerIn: parent; themeName: "preferences-system-time-symbolic"; size: 22; color: "white" }
        }
        Column {
            x: 84; y: Theme.space6 - 2
            width: parent.width - 84 - Theme.space6
            spacing: 2
            Txt { width: parent.width; text: "¿Ocultar el reloj superior?"; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
            Txt { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                text: "El widget de reloj ya está en el escritorio. Puedes ocultar el de la barra superior para evitar duplicados." }
        }
        Row {
            anchors { right: parent.right; rightMargin: Theme.space6; bottom: parent.bottom; bottomMargin: Theme.space4 }
            spacing: Theme.space2
            GlassButton { text: "Mantener ambos"; onClicked: win.askClock = false }
            GlassButton { accent: true; text: "Ocultar isla"; onClicked: { Desk.setHideIslandClock(true); win.askClock = false } }
        }
    }
}
