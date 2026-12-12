import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"

// Frame 23: al redimensionar una ventana flotante aparece su tamaño
// («1200 × 720») bajo la esquina inferior derecha. Hyprland no emite un
// evento de redimensionado: mientras la ventana activa flota se consulta su
// tamaño por el socket (sin procesos nuevos) y la etiqueta se muestra al cambiar.
PanelWindow {
    id: win
    WlrLayershell.namespace: "ranitax-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}
    visible: chip.opacity > 0.01

    readonly property var top: Hyprland.activeToplevel
    property var geo: null          // [x, y, w, h]
    property string key: ""

    function check() {
        const o = win.top?.lastIpcObject; if (!o || !o.size) return
        const k = (o.address || "") + ":" + o.size[0] + "x" + o.size[1]
        const sameWin = win.key.split(":")[0] === (o.address || "")
        if (sameWin && k !== win.key) { win.geo = [o.at[0], o.at[1], o.size[0], o.size[1]]; hide.restart() }
        win.key = k
    }
    Timer {
        // rápido si la ventana activa flota; lento si no (para enterarse de que ahora flota)
        interval: (win.top?.lastIpcObject?.floating ?? false) ? 150 : 1500
        repeat: true
        running: win.top !== null
        onTriggered: { Hyprland.refreshToplevels(); win.check() }
    }
    Timer { id: hide; interval: 1200 }

    Rectangle {
        id: chip
        opacity: hide.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        x: win.geo ? win.geo[0] + win.geo[2] - width : 0
        y: win.geo ? win.geo[1] + win.geo[3] + Theme.space3 : 0
        width: dims.implicitWidth + Theme.space4 * 2; height: 28; radius: 14
        color: Qt.alpha(Theme.glassBase, 0.92)
        border.width: 1; border.color: Theme.borderSpecular
        Txt { id: dims; anchors.centerIn: parent; width: implicitWidth; text: win.geo ? win.geo[2] + " × " + win.geo[3] : ""; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; font.features: { "tnum": 1 } }
    }
}
