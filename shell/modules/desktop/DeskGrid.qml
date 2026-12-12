import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

// Grilla radial de acomodo (Figma Frame 16): mientras se arrastra un widget
// aparecen celdas de vidrio alrededor, más visibles cerca del widget, y un
// fantasma morado marca dónde va a quedar al soltar. No recibe clics.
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

        Repeater {
            model: Math.ceil(win.width / Desk.step) * Math.ceil(win.height / Desk.step)
            Rectangle {
                required property int index
                readonly property int cols: Math.ceil(win.width / Desk.step)
                x: Desk.origin.x + (index % cols) * Desk.step
                y: Desk.origin.y + Math.floor(index / cols) * Desk.step
                width: Desk.step - 12; height: Desk.step - 12
                radius: Theme.radiusLg
                readonly property real dist: Math.hypot(x + width / 2 - win.center.x, y + height / 2 - win.center.y)
                opacity: Math.max(0, 1 - dist / 420)
                visible: opacity > 0.02
                color: Qt.alpha(Theme.hoverTint, 0.35)
                border.width: 1
                border.color: Theme.borderSpecular
            }
        }

        // dónde va a caer
        Rectangle {
            visible: win.d !== null
            x: win.target.x; y: win.target.y
            width: win.d ? win.d.w : 0; height: win.d ? win.d.h : 0
            radius: Theme.radiusLg
            color: Qt.alpha(Theme.accentPurple, 0.35)
            border.width: 1
            border.color: Qt.alpha(Theme.accentPurple, 0.8)
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
            Behavior on y { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
        }
    }
}
