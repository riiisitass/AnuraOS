import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Frame 23: al redimensionar una ventana flotante aparece su tamaño
// («1200 × 720») bajo la esquina inferior derecha. Hyprland no emite un
// evento de redimensionado: mientras la ventana activa flota se consulta su
// tamaño por el socket (sin procesos nuevos) y la etiqueta se muestra al cambiar.
// La ventana se crea al primer cambio de tamaño y se suelta después.
Scope {
    id: win
    readonly property var top: Hyprland.activeToplevel
    property var geo: null          // [x, y, w, h]
    property string key: ""
    property double moved: 0        // último cambio de tamaño o de ventana
    property var seen: ({})         // cuándo se vio activa cada ventana por primera vez

    function check() {
        const o = win.top?.lastIpcObject; if (!o || !o.size) return
        const k = (o.address || "") + ":" + o.size[0] + "x" + o.size[1]
        const sameWin = win.key.split(":")[0] === (o.address || "")
        // recién abierta, una ventana se acomoda sola y mostraba el aviso sin que nadie la tocara
        const now = Date.now()
        if (!win.seen[o.address]) win.seen[o.address] = now
        if (sameWin && k !== win.key && now - win.seen[o.address] > 3000) { win.geo = [o.at[0], o.at[1], o.size[0], o.size[1]]; hide.restart() }
        if (k !== win.key) win.moved = now
        win.key = k
    }
    Timer {
        // rápido solo mientras cambia: aquí todas las ventanas flotan, y se consultaban 5 veces por segundo sin parar
        property bool fast: false
        interval: fast ? 200 : 800
        repeat: true
        // en pantalla completa o en Modo Juego no hace falta (y ahorra CPU al jugar)
        running: win.top !== null && !SystemStatus.gameMode && !(win.top?.lastIpcObject?.fullscreen ?? false)
        onTriggered: { Hyprland.refreshToplevels(); win.check(); fast = Date.now() - win.moved < 4000 }
    }
    Timer { id: hide; interval: 1200 }

    LazyWindow {
        wanted: hide.running
        PanelWindow {
            id: view
            property bool on: false      // falso al crearse: entra con fundido
            Component.onCompleted: Qt.callLater(() => view.on = Qt.binding(() => hide.running))
            WlrLayershell.namespace: "anura-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}
            visible: chip.opacity > 0.01

            // contorno de la ventana mientras cambia de tamaño
            Rectangle {
                visible: chip.opacity > 0.01 && win.geo !== null
                opacity: chip.opacity * 0.9
                x: win.geo ? win.geo[0] - 2 : 0; y: win.geo ? win.geo[1] - 2 : 0
                width: win.geo ? win.geo[2] + 4 : 0; height: win.geo ? win.geo[3] + 4 : 0
                radius: Theme.radiusMd + 2
                color: "transparent"
                border.width: 2; border.color: Qt.alpha(Theme.accentPurple, 0.8)
            }
            Rectangle {
                id: chip
                opacity: view.on ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                // bajo la esquina inferior derecha; si no cabe (ventana hasta abajo), dentro de la ventana
                x: win.geo ? Math.max(Theme.space2, Math.min(view.width - width - Theme.space2, win.geo[0] + win.geo[2] - width)) : 0
                y: !win.geo ? 0 : win.geo[1] + win.geo[3] + Theme.space3 + height <= view.height - Theme.space2
                       ? win.geo[1] + win.geo[3] + Theme.space3 : win.geo[1] + win.geo[3] - height - Theme.space3
                width: row.implicitWidth + Theme.space4 * 2; height: 28; radius: 14
                color: Theme.menuSmoke
                border.width: 1; border.color: Theme.borderSpecular
                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "view-fullscreen-symbolic"; size: 14; color: Theme.textSecondary }
                    Txt { id: dims; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: win.geo ? win.geo[2] + " × " + win.geo[3] : ""; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; font.features: { "tnum": 1 } }
                }
            }
        }
    }
}
