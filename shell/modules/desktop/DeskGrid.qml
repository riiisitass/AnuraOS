import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../../components"

// Acomodo de widgets: mientras se arrastra uno aparecen puntitos de la grilla cerca
// y una marca de vidrio (DropGhost) donde va a quedar al soltar. No recibe clics.
PanelWindow {
    id: win
    required property var screenRef
    screen: screenRef

    WlrLayershell.namespace: "ranitax-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}
    visible: Prefs.snapGrid && (Desk.drag !== null || cells.opacity > 0.01)

    readonly property var d: Desk.drag
    readonly property point center: d ? Qt.point(d.x + d.w / 2, d.y + d.h / 2) : Qt.point(-1000, -1000)
    readonly property point target: d ? Desk.snap(d.x, d.y) : Qt.point(0, 0)

    Item {
        id: cells
        anchors.fill: parent
        opacity: Desk.drag !== null ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // puntitos de la grilla cerca del widget (antes, cuadrados grandes que recargaban la pantalla)
        Repeater {
            model: Math.ceil(win.width / Desk.step) * Math.ceil(win.height / Desk.step)
            Rectangle {
                required property int index
                readonly property int cols: Math.ceil(win.width / Desk.step)
                readonly property real gx: Desk.origin.x + (index % cols) * Desk.step
                readonly property real gy: Desk.origin.y + Math.floor(index / cols) * Desk.step
                x: gx - 2; y: gy - 2
                width: 4; height: 4; radius: 2
                readonly property real dist: Math.hypot(gx - win.center.x, gy - win.center.y)
                opacity: Math.max(0, 0.7 - dist / 500)
                visible: opacity > 0.02
                color: Theme.textPrimary
            }
        }

        // dónde va a caer
        DropGhost {
            visible: win.d !== null
            x: win.target.x; y: win.target.y
            width: win.d ? win.d.w : 0; height: win.d ? win.d.h : 0
        }
    }
}
