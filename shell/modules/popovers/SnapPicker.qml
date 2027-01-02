import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Zonas de acople (Super+Z): seis diseños en miniatura para acomodar la ventana activa en mitades,
// tercios o cuartos. Al pasar por una zona, un fantasma translúcido muestra en la pantalla dónde va a
// quedar; un clic (o Enter) la coloca. La ventana se elige al abrir, así cambiar el foco no la cambia.
// El trabajo lo hace `anura-ventana zona`, con el mismo hueco entre ventanas que el resto del sistema.
OverlayWindow {
    id: win
    name: "acople"
    fullScreen: true

    // ventana activa y área libre de su monitor (sin barra ni dock), en píxeles lógicos del monitor
    property var info: ({})
    readonly property bool ready: !!info.addr
    // el ícono de la app sale de su .desktop, como en Alt + Tab: muchas no lo llaman igual que su ventana
    readonly property string appIcon: !info.clase ? "" : AppProc.windowIcon(info.clase, info.titulo) || info.clase.toLowerCase()
    // zona bajo el puntero: [fx, fy, fw, fh] o null
    property var hot: null
    property int sel: 0                  // diseño elegido con el teclado
    property int zoneSel: 0              // zona dentro de ese diseño

    // zonas de cada diseño como [x, y, ancho, alto] en partes del área libre (1 = todo)
    readonly property var layouts: [
        { n: "Lado a lado", z: [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]] },
        { n: "Foco", z: [[0, 0, 0.6, 1], [0.6, 0, 0.4, 1]] },
        { n: "Arriba y abajo", z: [[0, 0, 1, 0.5], [0, 0.5, 1, 0.5]] },
        { n: "Columna central", z: [[0.2, 0, 0.6, 1], [0, 0, 0.2, 1], [0.8, 0, 0.2, 1]] },
        { n: "Rejilla", z: [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]] },
        { n: "Llenar o centrar", z: [[0, 0, 1, 1], [0.15, 0.1, 0.7, 0.8]] }
    ]

    onHotChanged: ghost.go(hot)
    onOpenChanged: if (open) { info = ({}); hot = null; sel = 0; zoneSel = 0; areaProc.running = true }

    Process {
        id: areaProc
        // el atajo (Super+Z) la anota antes de abrir: con el selector abierto el teclado es suyo y
        // Hyprland ya no tiene ventana activa. Abierto de otra forma, se pregunta ahora.
        command: ["sh", "-c", 'f="$XDG_RUNTIME_DIR/anura-acople.json"; if [ -s "$f" ] && [ $(( $(date +%s) - $(stat -c %Y "$f") )) -le 3 ]; then cat "$f"; else anura-ventana area; fi; rm -f "$f"']
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.info = JSON.parse(text); if (win.ready) win.hot = win.layouts[0].z[0] } catch (e) { win.info = ({}) }
            }
        }
    }

    function place(z) {
        if (!ready || !z) return
        Quickshell.execDetached(["anura-ventana", "zona", String(z[0]), String(z[1]), String(z[2]), String(z[3]), info.addr])
        Overlays.close()
    }

    // teclado: ←/→ recorren las zonas de un diseño, ↑/↓ cambian de diseño, 1 a 6 lo eligen (otra vez el mismo número, su
    // zona siguiente), Enter coloca
    onKeyPressed: e => {
        const num = e.key - Qt.Key_1
        if (num >= 0 && num < layouts.length) {
            zoneSel = sel === num ? (zoneSel + 1) % layouts[num].z.length : 0; sel = num
            hot = layouts[sel].z[zoneSel]; return
        }
        const L = layouts[sel].z
        if (e.key === Qt.Key_Right) zoneSel = (zoneSel + 1) % L.length
        else if (e.key === Qt.Key_Left) zoneSel = (zoneSel + L.length - 1) % L.length
        else if (e.key === Qt.Key_Down) { sel = (sel + 3) % layouts.length; zoneSel = 0 }
        else if (e.key === Qt.Key_Up) { sel = (sel + layouts.length - 3) % layouts.length; zoneSel = 0 }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { place(layouts[sel].z[Math.min(zoneSel, L.length - 1)]); return }
        else return
        hot = layouts[sel].z[zoneSel]
    }

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.28 : 0.16); opacity: win.shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast } } }

    // ── Fantasma: dónde va a quedar la ventana ─────────────────
    Rectangle {
        id: ghost
        readonly property real gx: (win.info.w ?? 0) + (win.info.hueco ?? 0)
        readonly property real gy: (win.info.h ?? 0) + (win.info.hueco ?? 0)
        // sin zona se queda donde estaba mientras se desvanece; la primera vez aparece ya en su sitio
        function go(z) {
            if (!z) return
            const h = win.info.hueco ?? 0, first = opacity < 0.05
            const nx = (win.info.x ?? 0) + z[0] * gx, ny = (win.info.y ?? 0) + z[1] * gy, nw = z[2] * gx - h, nh = z[3] * gy - h
            if (first) { animOn = false; x = nx; y = ny; width = nw; height = nh; animOn = true }
            else { x = nx; y = ny; width = nw; height = nh }
        }
        property bool animOn: true
        Behavior on x { enabled: ghost.animOn; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.25 } }
        Behavior on y { enabled: ghost.animOn; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.25 } }
        Behavior on width { enabled: ghost.animOn; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.25 } }
        Behavior on height { enabled: ghost.animOn; SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.25 } }
        radius: Theme.radiusLg
        color: Qt.alpha(Theme.accentPurple, 0.16)
        border.width: 2
        border.color: Qt.alpha(Theme.accentPurple, 0.75)
        opacity: win.shown && win.hot ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        // el ícono de la app en el centro del fantasma
        Icon {
            anchors.centerIn: parent
            size: Math.min(64, parent.height * 0.3)
            themeName: win.appIcon
            visible: parent.width > 120 && themeName !== ""
            opacity: 0.85
        }
    }

    // ── Tarjeta con los diseños ────────────────────────────
    GlassPanel {
        id: card
        // firme: el fantasma pasa por detrás y su borde cruzaba los diseños
        tint: Qt.alpha(Qt.tint(Qt.alpha(Theme.glassBase, 1), Theme.surfaceHigh), Prefs.solid ? 1 : 0.97)
        borderColor: Theme.panelBorder
        elevated: true
        blockInput: true
        radius: Theme.radiusXl
        width: grid.width + 20 * 2
        height: head.height + grid.height + 20 * 2 + Theme.space4 + (win.ready ? tip.height + Theme.space3 : 0)
        anchors.horizontalCenter: parent.horizontalCenter
        y: (win.info.y ?? 60) + Theme.space6
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.94
        scale: s
        transformOrigin: Item.Top
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }

        Item {
            id: head
            x: 20; y: 20
            width: grid.width; height: 40
            Icon { id: hIc; anchors.verticalCenter: parent.verticalCenter; size: 28
                   themeName: win.appIcon; visible: win.ready }
            Column {
                anchors { left: hIc.visible ? hIc.right : parent.left; leftMargin: hIc.visible ? Theme.space3 : 0; right: parent.right; verticalCenter: parent.verticalCenter }
                Txt { width: parent.width; font.weight: Font.DemiBold; elide: Text.ElideRight
                      text: win.ready ? "Acomodar ventana" : "No hay ventanas para acomodar" }
                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                      text: win.ready ? (win.info.titulo || win.info.clase) : "Selecciona una ventana y presiona Super+Z de nuevo" }
            }
        }

        Txt {
            id: tip
            visible: win.ready
            anchors { top: grid.bottom; topMargin: Theme.space3; horizontalCenter: parent.horizontalCenter }
            width: grid.width; horizontalAlignment: Text.AlignHCenter
            text: "Haz clic en una zona o usa las teclas 1 a 6 o las flechas y presiona Enter"
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize
        }
        Grid {
            id: grid
            x: 20
            anchors.top: head.bottom; anchors.topMargin: Theme.space4
            columns: 3
            spacing: Theme.space3
            opacity: win.ready ? 1 : 0.35
            enabled: win.ready

            Repeater {
                model: win.layouts
                Column {
                    id: tile
                    required property var modelData
                    required property int index
                    spacing: 6
                    // pantalla en miniatura, con la proporción del área libre
                    Rectangle {
                        id: mini
                        width: 150
                        height: Math.round(width * Math.min(0.75, Math.max(0.45, (win.info.h ?? 9) / (win.info.w ?? 16))))
                        radius: Theme.radiusMd
                        color: Qt.alpha(Theme.textPrimary, 0.05)
                        border.width: 1
                        border.color: win.sel === tile.index && !mouseIn ? Qt.alpha(Theme.accentPurple, 0.6) : Qt.alpha(Theme.textPrimary, 0.10)
                        Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                        readonly property bool mouseIn: tileHover.hovered
                        HoverHandler { id: tileHover }
                        readonly property real pad: 5
                        readonly property real gap: 4
                        Repeater {
                            model: tile.modelData.z
                            Rectangle {
                                id: zr
                                required property var modelData
                                required property int index
                                readonly property real gw: mini.width - mini.pad * 2 + mini.gap
                                readonly property real gh: mini.height - mini.pad * 2 + mini.gap
                                x: mini.pad + modelData[0] * gw
                                y: mini.pad + modelData[1] * gh
                                width: modelData[2] * gw - mini.gap
                                height: modelData[3] * gh - mini.gap
                                radius: 5
                                readonly property bool lit: zh.hovered || (!mini.mouseIn && win.sel === tile.index && win.zoneSel === index && win.hot !== null)
                                color: lit ? Theme.accentPurple : Qt.alpha(Theme.textPrimary, zh.hovered ? 0.22 : 0.13)
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                scale: zh.hovered ? 0.96 : 1
                                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                                HoverHandler {
                                    id: zh
                                    cursorShape: Qt.PointingHandCursor
                                    onHoveredChanged: if (hovered) { win.hot = zr.modelData; win.sel = tile.index; win.zoneSel = zr.index }
                                                      else if (win.hot === zr.modelData) win.hot = null
                                }
                                TapHandler { onTapped: win.place(zr.modelData) }
                            }
                        }
                    }
                    Txt { width: mini.width; horizontalAlignment: Text.AlignHCenter; text: (tile.index + 1) + " · " + tile.modelData.n
                          color: win.sel === tile.index ? Theme.textPrimary : Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
            }
        }
    }
}
