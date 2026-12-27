import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Vista de ventanas (Super + Tab): todas las ventanas del escritorio actual en una cuadrícula
// sobre el fondo desenfocado. Clic o Enter la enfoca, flechas eligen, Q / Supr la cierran,
// clic central también. Arriba, los escritorios: clic o su número para ir, y una ventana se lleva a otro
// arrastrándola hasta ahí. Capturas fijas (live: false): una sola copia por ventana al abrir.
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
    onWindowsChanged: current = Math.max(0, Math.min(current, windows.length - 1))
    // los escritorios con algo, el actual y uno libre para empezar otro
    readonly property int desk: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int desks: Math.min(9, Math.max(desk, ...Hyprland.workspaces.values.map(w => w.id), 1) + 1)
    function go(n) { if (n !== desk) { current = 0; Hyprland.dispatch("hl.dsp.focus({ workspace = " + n + " })") } }
    function send(h, n) { if (h && n > 0 && n !== desk) Hyprland.dispatch("hl.dsp.window.move({ workspace = " + n + ", follow = false, window = 'address:0x" + h.address + "' })") }
    property int over: 0              // escritorio bajo la ventana que se arrastra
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
        if (win.pending) Overlays.front("address:0x" + win.pending.address, win.pending.address)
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
    readonly property real areaH: height - topZone - bottomZone - 72 - strip.height - Theme.space6 - 32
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
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) { go(event.key - Qt.Key_0); event.accepted = true; return }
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

    // ── escritorios ──
    Row {
        id: strip
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.topZone + Theme.space4 + (win.shown ? 0 : -16)
        spacing: Theme.space3
        height: 76
        z: 1
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on y { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.5 } }
        function at(p) {
            for (let i = 0; i < tiles.count; i++) {
                const t = tiles.itemAt(i), q = t.mapFromItem(null, p.x, p.y)
                if (q.x >= -8 && q.y >= -8 && q.x <= t.width + 8 && q.y <= t.height + 8) return i + 1
            }
            return 0
        }
        Repeater {
            id: tiles
            model: win.desks
            Rectangle {
                id: tile
                required property int index
                readonly property int n: index + 1
                readonly property bool on: n === win.desk
                readonly property var apps: Hyprland.toplevels.values.filter(h => h.wayland && h.workspace?.id === n)
                width: 132; height: 76; radius: Theme.radiusMd
                color: win.over === n ? Theme.tonalContainer : on ? Theme.surfaceHighest : tileArea.containsMouse ? Theme.pressTint : Theme.hoverTint
                border.width: on || win.over === n ? 2 : 0; border.color: Theme.accentPurple
                scale: win.over === n ? 1.06 : 1
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Behavior on scale { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.002 } }
                Row {
                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 14 }
                    spacing: 4
                    Repeater {
                        model: tile.apps.slice(0, 4)
                        Icon { required property var modelData; size: 24; themeName: DesktopEntries.heuristicLookup(modelData.wayland?.appId ?? "")?.icon ?? "application-x-executable" }
                    }
                    Icon { visible: tile.apps.length === 0; size: 20; opacity: 0.6; themeName: "list-add-symbolic" }
                }
                Txt {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space2 }
                    width: implicitWidth
                    text: "Escritorio " + tile.n
                    font.pixelSize: Theme.labelSize + 1; font.weight: tile.on ? Font.DemiBold : Font.Medium
                    color: tile.on ? Theme.textPrimary : Theme.textSecondary
                }
                MouseArea { id: tileArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.go(tile.n) }
            }
        }
    }
    Txt {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: win.bottomZone + Theme.space3 }
        width: implicitWidth
        visible: win.windows.length > 0
        opacity: win.shown ? 1 : 0
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
        text: "Enter abre · Q cierra · 1 a " + win.desks + " cambia de escritorio · arrastra una ventana a otro escritorio para moverla"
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
        anchors.verticalCenterOffset: (win.topZone - win.bottomZone + strip.height + Theme.space6 - 32) / 2
        width: win.cols * win.cellW + (win.cols - 1) * win.gap
        height: win.rows * (win.cellH + win.labelH) + (win.rows - 1) * win.gap
        Repeater {
            // solo entra o sale la que cambió: con el arreglo suelto, al cerrar una se rehacían todas
            model: ScriptModel { values: win.windows }
            Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool sel: index === win.current
                property bool ready: false
                // la imagen se pide un momento después de crear la tarjeta: si la ventana se estaba cerrando, su aviso llega antes.
                // Pedirla de una ventana que ya no existe hace que Hyprland corte la conexión y se caiga el escritorio entero
                Timer { interval: 90; running: win.open && !card.ready; onTriggered: card.ready = true }
                Connections { target: win; function onOpenChanged() { if (!win.open) card.ready = false } }
                property bool dragging: false
                property point moved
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
                z: dragging ? 10 : 0
                transform: Translate { x: card.dragging ? card.moved.x : 0; y: card.dragging ? card.moved.y : 0 }
                scale: !win.shown ? 0.9 : dragging ? 0.45 : hover.hovered ? 1.03 : 1
                Behavior on opacity { NumberAnimation { duration: Motion.fast + card.index * 18; easing.type: Motion.fastEasing } }
                Behavior on scale { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.002 } }

                // clic: enfocarla; clic central: cerrarla (la × de arriba tiene su propia área)
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true
                    property point from
                    onPressed: m => { from = mapToItem(null, m.x, m.y); card.moved = Qt.point(0, 0); card.dragging = false }
                    onPositionChanged: m => {
                        if (!(pressedButtons & Qt.LeftButton)) return
                        const p = mapToItem(null, m.x, m.y)
                        if (!card.dragging && Math.hypot(p.x - from.x, p.y - from.y) < 12) return
                        card.dragging = true
                        card.moved = Qt.point(p.x - from.x, p.y - from.y)
                        win.over = strip.at(p)
                    }
                    onReleased: m => {
                        if (card.dragging) win.send(card.modelData, win.over)
                        else if (containsMouse || m.button === Qt.MiddleButton) { if (m.button === Qt.MiddleButton) win.closeAt(card.index); else win.activate(card.index) }
                        card.dragging = false; win.over = 0
                    }
                    onCanceled: { card.dragging = false; win.over = 0 }
                }

                // marco de la miniatura: conserva la proporción de la ventana dentro de la celda 16:9
                ClippingRectangle {
                    id: frame
                    readonly property real ar: shot.sourceSize.width > 0 ? shot.sourceSize.width / shot.sourceSize.height : 16 / 9
                    width: Math.min(win.cellW, win.cellH * ar)
                    height: width / ar
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (win.cellH - height) / 2
                    radius: Theme.radiusMd
                    color: Theme.sunken(0.35)
                    border.width: card.sel || hover.hovered ? 2 : 0
                    border.color: card.sel ? Theme.accentPurple : Qt.alpha(Theme.accentPurple, 0.6)
                    ScreencopyView {
                        id: shot
                        anchors.fill: parent
                        captureSource: win.open && card.ready ? card.modelData.wayland : null
                        live: false
                        opacity: hasContent ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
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
                        opacity: hover.hovered || card.sel ? 1 : 0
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
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: card.entry?.icon ?? "application-x-executable"; size: 24 }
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
