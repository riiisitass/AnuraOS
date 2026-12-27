import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Selector de ventanas (Figma Frame 28): coverflow 3D con la ventana elegida
// al frente y las demás inclinadas a los lados; debajo, el ícono y el nombre.
// Hyprland: Alt + Tab → `ipc call switcher next`. Con el selector abierto el
// teclado es nuestro: Tab / Shift+Tab / flechas mueven, soltar Alt o Enter activa.
OverlayWindow {
    id: win
    name: "switcher"

    // en orden de uso: el padre conserva `mru` aunque Switcher se descargue al cerrarse
    property var mru: []
    readonly property var windows: {
        const all = ToplevelManager.toplevels.values.slice()
        const rank = t => { const i = mru.indexOf(t); return i < 0 ? 1000 : i }
        return all.map((t, i) => ({ t: t, i: i })).sort((a, b) => (rank(a.t) - rank(b.t)) || (a.i - b.i)).map(x => x.t)
    }
    property int current: 0

    // Hyprland avisa cuándo se suelta Alt (`ipc call switcher release`). Son dos avisos sueltos y pueden llegar
    // al revés: si se soltó recién, el Alt + Tab que llega después cambia de ventana sin mostrar el selector.
    property double releasedAt: 0
    property double activatedAt: 0
    property var picked: null            // la recién elegida: tarda un momento en figurar como la última usada
    function altReleased() {
        if (open || Overlays.active === "switcher") activate()
        else if (Date.now() - activatedAt > 600) releasedAt = Date.now()
    }
    function next(step) {
        // recién abierto: Alt+Tab va a la ventana anterior y Alt+Mayús+Tab a la última
        if (!open && Overlays.active !== "switcher") {
            const now = Date.now() - activatedAt < 600 ? windows.indexOf(picked) : -1
            current = windows.length > 1 ? (step < 0 ? windows.length - 1 : now > 0 ? 0 : 1) : 0
            if (Date.now() - releasedAt < 300) { releasedAt = 0; activate(); return }
            Overlays.open("switcher"); return
        }
        if (windows.length) current = (current + step + windows.length) % windows.length
    }
    function hyprOf(t) { return Hyprland.toplevels.values.find(h => h.wayland === t) ?? null }
    function minimized(t) { const h = hyprOf(t); return !!(h && h.workspace && h.workspace.name.indexOf("special:minimizadas") === 0) }
    function activate() {
        const w = windows[current]
        activatedAt = Date.now(); picked = w ?? null
        Overlays.close()
        if (!w) return
        // si estaba minimizada, primero vuelve al escritorio actual
        const h = hyprOf(w), ws = Hyprland.focusedWorkspace
        if (minimized(w) && h && ws)
            Hyprland.dispatch("hl.dsp.window.move({ workspace = '" + ws.id + "', follow = false, window = 'address:0x" + h.address + "' })")
        // el foco va después de que el overlay suelte el teclado: activarla en el acto no servía,
        // porque al cerrarse la capa Hyprland devolvía el foco a la ventana de antes
        pending = w; focusLater.restart()
    }
    property var pending: null
    Timer { id: focusLater; interval: 120; onTriggered: {
        // por Hyprland y no con activate(): una ventana recién sacada de las minimizadas quedaba sin foco
        const h = win.pending ? win.hyprOf(win.pending) : null
        if (h) Overlays.front("address:0x" + h.address, h.address)
        else if (win.pending) win.pending.activate()
        win.pending = null
    } }
    // Supr o Q con el selector abierto: cierra la ventana elegida sin salir
    function closeCurrent() {
        const w = windows[current]
        if (!w) return
        w.close()
        if (windows.length <= 1) Overlays.close()
        else if (current >= windows.length - 1) current = Math.max(0, current - 1)
    }
    function entryFor(w) { return w ? DesktopEntries.heuristicLookup(w.appId) : null }

    onKeyPressed: event => {
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) { next(1); event.accepted = true }
        else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) { next(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { activate(); event.accepted = true }
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Q) { closeCurrent(); event.accepted = true }
    }
    onKeyReleased: event => { if (event.key === Qt.Key_Alt && win.open) win.activate() }

    // velo suave
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.5) }

    Item {
        id: flow
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        // al abrir, las tarjetas salen de detrás de la elegida y se abren como una mano de cartas
        property real spread: win.shown ? 1 : 0
        Behavior on spread { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }

        // sin ventanas: ícono en plano tonal, título y pista, como el resto de estados vacíos
        Column {
            anchors.centerIn: parent
            visible: win.windows.length === 0
            spacing: Theme.space2
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 56; height: 56; radius: Theme.radiusMd
                color: Theme.hoverTint
                Icon { anchors.centerIn: parent; themeName: "window-new-symbolic"; size: 26; opacity: 0.7 }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth
                text: "No hay ventanas abiertas"
                font.pixelSize: Theme.titleSize
                font.weight: Font.Medium
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth
                text: "Abre una app desde el dock o con Super"
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }
        }

        Repeater {
            // al cerrar una (Q), las demás se corren a su lugar sin volver a crearse ni capturarse
            model: ScriptModel { values: win.windows }
            Item {
                id: card
                property bool ready: false
                // la imagen se pide un momento después de crear la tarjeta: si la ventana se estaba cerrando, su aviso llega antes.
                // Pedirla de una ventana que ya no existe hace que Hyprland corte la conexión y se caiga el escritorio entero
                Timer { interval: 90; running: win.open && !card.ready; onTriggered: card.ready = true }
                Connections { target: win; function onOpenChanged() { if (!win.open) card.ready = false } }
                required property var modelData
                required property int index
                // posición relativa a la ventana elegida, con vuelta circular
                readonly property int n: win.windows.length
                readonly property real rel: {
                    let r = index - win.current
                    if (r > n / 2) r -= n
                    if (r < -n / 2) r += n
                    return r
                }
                readonly property bool front: rel === 0
                // recién creada, la tarjeta aparece en su lugar (sin resortear desde el borde izquierdo)
                property bool placed: false
                Component.onCompleted: Qt.callLater(() => card.placed = true)
                visible: opacity > 0.01
                z: 10 - Math.abs(rel)
                width: 600; height: 390
                x: flow.width / 2 - width / 2 + (front ? 0 : Math.sign(rel) * (250 + (Math.abs(rel) - 1) * 130))
                y: flow.height / 2 - height / 2 - 40
                scale: front ? 1 : 0.78 - (Math.abs(rel) - 1) * 0.06
                // la cuarta ya no se ve: se apaga mientras se corre, en vez de desaparecer de golpe
                opacity: front ? 1 : Math.abs(rel) > 3 ? 0 : 0.85 - (Math.abs(rel) - 1) * 0.2
                Behavior on opacity { enabled: card.placed; NumberAnimation { duration: Motion.release; easing.type: Motion.ambientEasing } }
                Behavior on x { enabled: card.placed; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
                Behavior on scale { enabled: card.placed; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                transform: [Rotation {
                    origin.x: card.width / 2; origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: card.front ? 0 : -Math.sign(card.rel) * 32
                    Behavior on angle { enabled: card.placed; NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                }, Translate { x: (flow.spread - 1) * (card.x - (flow.width - card.width) / 2) * 0.7 }]

                GlassPanel {
                    anchors.fill: parent
                    implicitWidth: 0; implicitHeight: 0   // tamaño del padre, sin depender del contenido
                    elevated: true
                    radius: Theme.radiusLg
                    borderColor: card.front ? Theme.accentPurple : Theme.smokeBorder
                    // gris ahumado casi opaco (las tarjetas se superponen), con el velo del resto del vidrio
                    tint: Theme.isDark ? Qt.rgba(0.13, 0.14, 0.18, 0.92) : Qt.rgba(0.96, 0.97, 0.99, 0.92)
                    veil: true

                    // barra de título
                    Txt {
                        x: Theme.space4; y: Theme.space3
                        width: parent.width - 100
                        text: (card.modelData.title || card.modelData.appId) + (win.minimized(card.modelData) ? "  · minimizada" : "")
                        font.pixelSize: Theme.labelSize + 1
                        font.weight: Font.Medium
                    }
                    // botones sobrios de AnuraOS (solo de referencia; la tarjeta entera se elige con un clic)
                    Txt {
                        anchors { right: parent.right; rightMargin: Theme.space4; top: parent.top; topMargin: Theme.space3 }
                        width: implicitWidth
                        text: "−   □   ×"
                        color: Theme.textSecondary
                        font.pixelSize: Theme.labelSize + 1
                    }
                    // vista previa en vivo si el compositor la permite; si no, el ícono grande
                    Rectangle {
                        id: preview
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: parent.top; margins: Theme.space3; topMargin: 40 }
                        radius: Theme.radiusMd
                        color: Theme.sunken(0.35)
                        clip: true
                        ScreencopyView {
                            id: shot
                            anchors.fill: parent
                            captureSource: win.open && card.ready && Math.abs(card.rel) <= 2 ? card.modelData : null
                            live: false
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: !shot.hasContent
                            themeName: win.entryFor(card.modelData)?.icon ?? "application-x-executable"
                            size: 96
                        }
                    }
                }
                TapHandler { onTapped: { win.current = card.index; win.activate() } }
            }
        }

        // ícono y nombre de la ventana elegida: el ícono monta el borde de la tarjeta, por delante de ella
        Column {
            z: 20
            visible: win.windows.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: flow.height / 2 + 390 / 2 - 40 - 32
            spacing: Theme.space3
            Rectangle {
                id: badge
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64; height: 64; radius: 18
                // un saltito al cambiar de ventana
                Connections { target: win; function onCurrentChanged() { if (win.shown) hop.restart() } }
                Hop { id: hop; target: badge }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                Icon { anchors.centerIn: parent; size: 40; themeName: win.entryFor(win.windows[win.current])?.icon ?? "application-x-executable" }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: nm.implicitWidth + Theme.space6 * 2
                height: 36; radius: Theme.radiusXs + 2
                color: Theme.glassElevated
                border.width: 1; border.color: Theme.innerBorder
                Txt {
                    id: nm
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, 400)
                    text: AppProc.title(win.entryFor(win.windows[win.current]), win.windows[win.current]?.appId ?? "") + (win.windows.length > 1 ? "  ·  " + (win.current + 1) + " de " + win.windows.length : "")
                    font.weight: Font.DemiBold
                }
            }
        }

        // leyenda
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - win.bottomZone - height - Theme.space6
            width: legend.implicitWidth + Theme.space6 * 2
            height: 40; radius: Theme.radiusMd
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Txt { id: legend; anchors.centerIn: parent; width: implicitWidth; text: "Alt + Tab siguiente  ·  Shift + Tab anterior  ·  Q cerrar ventana  ·  Esc cancelar"; font.pixelSize: Theme.labelSize + 1 }
        }
    }
}
