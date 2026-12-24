import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"

// Localizador del puntero: dos toques seguidos de Ctrl (lo detecta Hyprland, hypr/keybinds.lua) dibujan un
// anillo en el acento que se cierra sobre el puntero, para encontrarlo en monitores grandes o con varios.
// La ventana existe solo mientras dura la animación y no recibe clics.
Scope {
    id: root
    property real gx: 0
    property real gy: 0
    property bool active: false

    // coordenadas globales de Hyprland (como hl.get_cursor_pos)
    function locate(x, y) {
        gx = x; gy = y
        active = false
        active = true
    }

    LazyLoader {
        active: root.active
        PanelWindow {
            id: win
            readonly property var scr: Quickshell.screens.find(s => root.gx >= s.x && root.gx < s.x + s.width
                                                                  && root.gy >= s.y && root.gy < s.y + s.height) ?? Quickshell.screens[0]
            screen: scr
            WlrLayershell.namespace: "anura-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}

            Item {
                id: spot
                x: root.gx - win.scr.x
                y: root.gy - win.scr.y
                property real k: 0          // 0 → 1 a lo largo de la animación

                // halo suave que se aprieta hacia el puntero
                Rectangle {
                    anchors.centerIn: parent
                    width: 64; height: 64; radius: 32
                    color: Theme.accentPurple
                    opacity: 0.18 * (1 - spot.k)
                    scale: 3.4 - 2.4 * spot.k
                }
                // anillo
                Rectangle {
                    anchors.centerIn: parent
                    width: 64; height: 64; radius: 32
                    color: "transparent"
                    border.width: 3
                    border.color: Qt.lighter(Theme.accentPurple, 1.25)
                    opacity: spot.k < 0.15 ? spot.k / 0.15 : 1 - Math.max(0, spot.k - 0.7) / 0.3
                    scale: 3 - 2.4 * spot.k
                }
                NumberAnimation on k {
                    from: 0; to: 1
                    duration: Motion.reveal
                    easing.type: Easing.OutCubic
                    running: true
                    onFinished: root.active = false
                }
            }
        }
    }
}
