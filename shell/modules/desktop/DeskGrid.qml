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

    // capa desenfocada por Hyprland (vidrio real) y bajo los widgets, sobre el fondo
    WlrLayershell.namespace: "ranitax-desktop"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}
    visible: Desk.drag !== null || cells.opacity > 0.01

    readonly property var d: Desk.drag
    readonly property point center: d ? Qt.point(d.x + d.w / 2, d.y + d.h / 2) : Qt.point(-1000, -1000)
    readonly property point target: d ? Desk.snap(d.x, d.y) : Qt.point(0, 0)
    readonly property real half: Desk.step / 2      // casillas del tamaño de un ícono

    // sin grilla: líneas de alineación con los otros widgets (como las guías de un editor de diseño)
    readonly property var guide: d && !Prefs.snapGrid ? Desk.alignLines(d.id, d.x, d.y) : ({ x: null, y: null })
    Rectangle {
        visible: win.guide.x !== null
        x: (win.guide.x ?? 0) + (win.d?.ox ?? 0) - 1; y: 0; width: 2; height: win.height
        color: Qt.alpha(Theme.accentCyan, 0.8)
    }
    Rectangle {
        visible: win.guide.y !== null
        y: (win.guide.y ?? 0) + (win.d?.oy ?? 0) - 1; x: 0; height: 2; width: win.width
        color: Qt.alpha(Theme.accentCyan, 0.8)
    }

    Item {
        id: cells
        anchors.fill: parent
        opacity: Prefs.snapGrid && Desk.drag !== null ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // casillas finas de la grilla alrededor del widget, que se desvanecen con la distancia
        Repeater {
            model: Math.ceil(win.width / win.half) * Math.ceil(win.height / win.half)
            DropGhost {
                required property int index
                readonly property int cols: Math.ceil(win.width / win.half)
                readonly property real gx: Desk.origin.x + (index % cols) * win.half
                readonly property real gy: Desk.origin.y + Math.floor(index / cols) * win.half
                readonly property real far: Math.hypot(gx + win.half / 2 - win.center.x, gy + win.half / 2 - win.center.y)
                readonly property real reach: win.d ? Math.max(win.d.w, win.d.h) * 0.85 + 120 : 1
                readonly property real k: win.d ? Math.max(0, 1 - far / reach) : 0
                animate: false
                x: gx + 5; y: gy + 5
                width: win.half - 10; height: win.half - 10
                radius: Theme.radiusMd
                shown: k > 0 && gx + win.half <= win.width && gy + win.half <= win.height
                visible: opacity > 0.01
                fade: k * k
                strength: 0.15 + 0.4 * k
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
