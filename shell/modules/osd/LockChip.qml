import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Al tocar Bloq Mayús: cápsula breve bajo la isla central («Mayúsculas activadas»).
// Hyprland avisa por IPC al soltar la tecla (bind sin consumirla) y el estado se lee
// una sola vez de `hyprctl devices`: nada corre mientras no se toca la tecla.
PanelWindow {
    id: win
    WlrLayershell.namespace: "anura-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: Theme.barMargin + Theme.barHeight + Theme.space3
    implicitWidth: chip.width + Theme.space6
    implicitHeight: chip.height + Theme.space4
    color: "transparent"
    mask: Region {}
    visible: chip.opacity > 0.01

    property bool on: false
    function check() { if (!probe.running) probe.running = true }

    Process {
        id: probe
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards || []
                    const main = kb.find(k => k.main) || kb[0]
                    if (!main) return
                    win.on = !!main.capsLock
                    hide.restart()
                } catch (e) {}
            }
        }
    }
    Timer { id: hide; interval: 1400 }

    Rectangle {
        id: chip
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.space1
        width: row.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
        color: Theme.menuSmoke
        border.width: 1; border.color: Theme.borderSpecular
        // entra desde arriba con resorte; sale con un fundido rápido
        opacity: hide.running ? 1 : 0
        property real s: hide.running ? 1 : 0.9
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: Motion.qtEpsilon } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: Theme.space2
            // tecla dibujada: «A» con un punto que se enciende en el acento
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22; radius: 6
                color: win.on ? Qt.alpha(Theme.accentPurple, 0.22) : Theme.pressTint
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Txt { anchors.centerIn: parent; width: implicitWidth; text: "A"; font.pixelSize: Theme.labelSize; font.weight: Font.Bold
                      color: win.on ? Theme.accentPurple : Theme.textSecondary }
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                text: win.on ? "Mayúsculas activadas" : "Mayúsculas desactivadas"
                font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
            }
        }
    }
}
