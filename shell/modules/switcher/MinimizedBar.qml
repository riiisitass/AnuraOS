import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../theme"
import "../../components"

// Barra sobre el dock mientras se ven las ventanas minimizadas (Super+H): sin ella parecían ventanas
// normales y no se sabía cómo devolverlas. Existe solo mientras se ven (la crea shell.qml).
PanelWindow {
    id: win
    readonly property var windows: Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.name.indexOf("special:minimizadas") === 0)
    function hide() { Hyprland.dispatch("hl.dsp.workspace.toggle_special('minimizadas')") }
    function bringAll() {
        const ws = Hyprland.focusedWorkspace, l = windows.map(t => t.address)
        if (!ws) return
        hide()
        l.forEach(a => Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + ws.id + "', follow = false, window = 'address:0x" + a + "' })"))
    }
    WlrLayershell.namespace: "anura-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    margins.bottom: Theme.barMargin + Theme.dockHeight + Theme.space4
    implicitWidth: card.width; implicitHeight: card.height
    color: "transparent"

    GlassPanel {
        id: card
        elevated: true; radius: height / 2
        width: line.width + Theme.space4 + Theme.space2; height: 48
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Row {
            id: line
            x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.space3
            Txt {
                anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; font.weight: Font.Medium
                text: win.windows.length === 0 ? "No hay ventanas minimizadas" : win.windows.length === 1 ? "1 ventana minimizada" : win.windows.length + " ventanas minimizadas"
            }
            Row {
                spacing: Theme.space2
                GlassButton { height: 32; visible: win.windows.length > 0; primary: true; text: win.windows.length === 1 ? "Restaurar" : "Restaurar todas"; onClicked: win.bringAll() }
                GlassButton { height: 32; text: "Ocultar"; onClicked: win.hide() }
            }
        }
    }
}
