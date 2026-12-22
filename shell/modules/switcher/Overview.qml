import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Vista de ventanas (Super + Tab): todas las ventanas del escritorio actual en una cuadrícula
// sobre el fondo desenfocado. Clic o Enter la enfoca, flechas eligen, Q / Supr la cierran,
// clic central también. Capturas fijas (live: false): una sola copia por ventana al abrir.
OverlayWindow {
    id: win
    name: "overview"
    scrim: true

    readonly property var windows: {
        const ws = Hyprland.focusedWorkspace
        if (!ws) return []
        return Hyprland.toplevels.values.filter(h => h.wayland && h.workspace && h.workspace.id === ws.id)
    }
    property int current: 0
    onOpenChanged: if (open) {
        const a = Hyprland.activeToplevel
        current = Math.max(0, windows.indexOf(windows.find(h => h === a)))
    }

    function activate(i) {
        const h = windows[i]
        Overlays.close()
        if (!h) return
        // el foco después de que la capa suelte el teclado (igual que en Alt + Tab)
        pending = h; focusLater.restart()
    }
    property var pending: null
    Timer { id: focusLater; interval: 120; onTriggered: {
        if (win.pending) Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + win.pending.address + "' })")
        win.pending = null
    } }
    function closeAt(i) {
        const h = windows[i]
        if (!h) return
        h.wayland.close()
        if (windows.length <= 1) Overlays.close()
        else if (current >= windows.length - 1) current = Math.max(0, current - 1)
    }

    // cuadrícula: el número de columnas que deja las miniaturas más grandes (pensadas en 16:9)
    readonly property real gap: Theme.space6
    readonly property real labelH: 34
    readonly property real areaW: width - 96
    readonly property real areaH: height - topZone - bottomZone - 72
    readonly property int cols: {
        const n = windows.length
        if (n <= 1) return 1
        let best = 1, bestW = 0
        for (let c = 1; c <= n; c++) {
            const r = Math.ceil(n / c)
            const cw = (areaW - (c - 1) * gap) / c
            const ch = (areaH - (r - 1) * gap) / r - labelH
            const w = Math.min(cw, ch * 16 / 9)
            if (w > bestW) { bestW = w; best = c }
        }
        return best
    }
    readonly property int rows: Math.max(1, Math.ceil(windows.length / cols))
    readonly property real cellW: Math.min((areaW - (cols - 1) * gap) / cols, ((areaH - (rows - 1) * gap) / rows - labelH) * 16 / 9, 760)
    readonly property real cellH: cellW * 9 / 16

    onKeyPressed: event => {
        const n = windows.length
        if (!n) return
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) current = (current + 1) % n
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) current = (current - 1 + n) % n
        else if (event.key === Qt.Key_Down) current = Math.min(n - 1, current + cols)
        else if (event.key === Qt.Key_Up) current = Math.max(0, current - cols)
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) activate(current)
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Q) closeAt(current)
        else return
        event.accepted = true
    }

    // sin ventanas: el mismo estado vacío que Alt + Tab
    Column {
        anchors.centerIn: parent
        visible: win.windows.length === 0
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        spacing: Theme.space2
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56; height: 56; radius: Theme.radiusMd
            color: Theme.hoverTint
            Icon { anchors.centerIn: parent; themeName: "window-new-symbolic"; size: 26; opacity: 0.7 }
        }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Este escritorio no tiene ventanas"; font.pixelSize: Theme.titleSize; font.weight: Font.Medium }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Abre una app desde el dock o con Super"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
    }

    // cuadrícula a mano: la última fila, si queda corta, va centrada, y al cerrar una ventana
    // las demás se reacomodan deslizándose
    Item {
        id: grid
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (win.topZone - win.bottomZone) / 2
        width: win.cols * win.cellW + (win.cols - 1) * win.gap
        height: win.rows * (win.cellH + win.labelH) + (win.rows - 1) * win.gap
        Repeater {
            model: win.windows
            Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: index === win.current
                readonly property var entry: DesktopEntries.heuristicLookup(modelData.wayland?.appId ?? "")
                width: win.cellW
                height: win.cellH + win.labelH
                readonly property int row: Math.floor(index / win.cols)
                readonly property int inRow: Math.min(win.cols, win.windows.length - row * win.cols)
                x: (grid.width - (inRow * win.cellW + (inRow - 1) * win.gap)) / 2 + (index - row * win.cols) * (win.cellW + win.gap)
                y: row * (win.cellH + win.labelH + win.gap)
                Behavior on x { enabled: win.shown; SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.5 } }
                Behavior on y { enabled: win.shown; SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.5 } }

                // entrada: crece desde un poco más chica, con un leve escalonado por posición
                opacity: win.shown ? 1 : 0
                scale: win.shown ? (hover.hovered ? 1.03 : 1) : 0.9
                Behavior on opacity { NumberAnimation { duration: Motion.fast + card.index * 18; easing.type: Motion.fastEasing } }
                Behavior on scale { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.002 } }

                // clic: enfocarla; clic central: cerrarla (la × de arriba tiene su propia área)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => mouse.button === Qt.MiddleButton ? win.closeAt(card.index) : win.activate(card.index)
                }

                // marco de la miniatura: conserva la proporción de la ventana dentro de la celda 16:9
                Rectangle {
                    id: frame
                    readonly property real ar: shot.sourceSize.width > 0 ? shot.sourceSize.width / shot.sourceSize.height : 16 / 9
                    width: Math.min(win.cellW, win.cellH * ar)
                    height: width / ar
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (win.cellH - height) / 2
                    radius: Theme.radiusMd
                    color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.35) : Theme.surfaceHigh
                    clip: true
                    border.width: card.sel || hover.hovered ? 2 : 0
                    border.color: card.sel ? Theme.accentPurple : Qt.alpha(Theme.accentPurple, 0.6)
                    ScreencopyView {
                        id: shot
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        captureSource: win.open ? card.modelData.wayland : null
                        live: false
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: !shot.hasContent
                        themeName: card.entry?.icon ?? "application-x-executable"
                        size: Math.min(96, frame.height * 0.4)
                    }
                    // cerrar: aparece al pasar el puntero
                    Rectangle {
                        anchors { top: parent.top; right: parent.right; margins: Theme.space2 }
                        width: 28; height: 28; radius: 14
                        color: xArea.containsMouse ? Theme.error : Qt.rgba(0, 0, 0, 0.55)
                        opacity: hover.hovered ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        Icon { anchors.centerIn: parent; themeName: "window-close-symbolic"; size: 14; color: "white" }
                        MouseArea { id: xArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.closeAt(card.index) }
                    }
                }

                // ícono y nombre de la ventana, centrados bajo la miniatura
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: frame.y + frame.height + Theme.space2
                    spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: card.entry?.icon ?? "application-x-executable"; size: 18 }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, win.cellW - 40)
                        text: card.modelData.title || card.entry?.name || card.modelData.wayland?.appId || ""
                        font.weight: card.sel ? Font.DemiBold : Font.Medium
                        color: card.sel ? Theme.textPrimary : Theme.textSecondary
                    }
                }

                HoverHandler { id: hover; onHoveredChanged: if (hovered) win.current = card.index }
            }
        }
    }
}
