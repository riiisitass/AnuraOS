import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Selector de ventanas (Figma Frame 28): coverflow 3D con la ventana elegida
// al frente y las demás inclinadas a los lados; debajo, el ícono y el nombre.
// Hyprland: Alt + Tab → `ipc call switcher next`. Con el selector abierto el
// teclado es nuestro: Tab / Shift+Tab / flechas / rueda mueven, soltar Alt o Enter activa.
// Super + Tab (y tres dedos hacia arriba) abre el mismo carrusel, pero fijo: queda abierto hasta elegir (`sticky`).
OverlayWindow {
    id: win
    name: "switcher"
    scrim: true
    property bool sticky: false
    // no queda guardada ninguna foto de tus ventanas al soltarse el carrusel
    // las miniaturas quedan (en memoria, solo de esta sesión) para mostrarse al instante la próxima vez; al salir se
    // borran las de ventanas que ya se cerraron
    Component.onDestruction: Quickshell.execDetached(["sh", "-c", 'cd "$XDG_RUNTIME_DIR/anura-ventanas" 2>/dev/null || exit 0
for f in *.jpg; do case " $1 " in *" ${f%%-*} "*) ;; *) rm -f -- "$f" ;; esac; done', "limpia", Hyprland.toplevels.values.map(t => t.lastIpcObject?.stableId ?? "").join(" ")])
    onOpenChanged: if (open) { Hyprland.refreshToplevels(); if (sticky) current = 0 }
    onWindowsChanged: current = Math.max(0, Math.min(current, windows.length - 1))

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
        if (open || Overlays.active === win.name) activate()
        else if (Date.now() - activatedAt > 600) releasedAt = Date.now()
    }
    function next(step) {
        // recién abierto: Alt+Tab va a la ventana anterior y Alt+Mayús+Tab a la última
        if (!open && Overlays.active !== win.name) {
            const now = Date.now() - activatedAt < 600 ? windows.indexOf(picked) : -1
            current = windows.length > 1 ? (step < 0 ? windows.length - 1 : now > 0 ? 0 : 1) : 0
            if (Date.now() - releasedAt < 300) { releasedAt = 0; activate(); return }
            Overlays.open(win.name); return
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
    function closeCurrent() { closeAt(current) }
    function closeAt(i) {
        const w = windows[i]
        if (!w) return
        w.close()
        if (windows.length <= 1) Overlays.close()
    }
    // las ventanas del propio shell comparten clase: su ícono sale del título (si no, el verde genérico de Quickshell)
    function iconFor(w) {
        if (w?.appId === "org.quickshell") return w.title === "Anura Store" ? "anura-tienda" : w.title === "Clips" ? "camera-video" : "preferences-system"
        return entryFor(w)?.icon ?? "application-x-executable"
    }
    function entryFor(w) { return w ? DesktopEntries.heuristicLookup(w.appId) : null }

    onKeyPressed: event => {
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) { next(1); event.accepted = true }
        else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) { next(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || (sticky && event.key === Qt.Key_Space)) { activate(); event.accepted = true }
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Q) { closeCurrent(); event.accepted = true }
    }
    onKeyReleased: event => { if (event.key === Qt.Key_Alt && win.open && !win.sticky) win.activate() }

    // Modo Ligero no tiene Blur: un velo casi sólido, para que no se mezclen con las ventanas de atrás
    Rectangle { visible: Prefs.lightMode; anchors.fill: parent; color: Qt.alpha(Theme.glassBase, 0.82) }

    // la rueda y el panel táctil pasan de una a otra; un gesto largo no salta varias de golpe
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        orientation: Qt.Vertical
        property real sum: 0
        onWheel: e => {
            sum += e.angleDelta.y || e.angleDelta.x
            if (Math.abs(sum) >= 120) { win.next(sum < 0 ? 1 : -1); sum = 0 }
        }
    }

    Item {
        id: flow
        anchors.fill: parent
        // tamaño de la vista previa según la pantalla, y su centro (deja sitio al nombre y a la ayuda)
        readonly property real maxW: Math.min(width * 0.46, 1100)
        readonly property real maxH: height * (height < 900 ? 0.44 : 0.5)
        readonly property real midY: height / 2 - 56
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
            id: cards
            // al cerrar una (Q), las demás se corren a su lugar sin volver a crearse ni capturarse
            model: ScriptModel { values: win.windows }
            Item {
                id: card
                required property var modelData
                required property int index
                // la foto la toma grim, un programa aparte. Pedirla desde aquí con ScreencopyView de una ventana que se estaba
                // cerrando hacía que Hyprland cortara la conexión y se cayera el escritorio entero; así, solo falta esa foto
                readonly property string shotId: hypr?.lastIpcObject?.stableId ?? ""
                readonly property bool want: win.open && Math.abs(rel) <= 2 && shotId !== ""
                property bool seen: false         // una por apertura: al volver a la misma tarjeta no se repite
                onWantChanged: if (want && !seen) { seen = true; grab.running = true }
                Connections { target: win; function onOpenChanged() { if (!win.open) card.seen = false } }
                Process {
                    id: grab
                    // primero la de la vez anterior, si hay; la nueva espera su turno (la elegida va antes). Todas a la vez
                    // se estorbaban, y en equipos lentos se pasaban del tiempo y no salía ninguna
                    command: ["sh", "-c", 'd="$XDG_RUNTIME_DIR/anura-ventanas"; mkdir -p -m 700 "$d"; for o in "$d/$1"-*.jpg; do [ -s "$o" ] && echo "$o"; done
sleep "$2"; exec 9>"$d/turno"; flock -w 40 9 || exit 0; f="$d/$1-$(date +%s%N).tmp"
if timeout 12 grim -T "$1" -t jpeg -q 88 "$f" 9>&-; then n="${f%.tmp}.jpg"; mv -- "$f" "$n"; echo "$n"; for o in "$d/$1"-*.jpg; do [ "$o" = "$n" ] || rm -f -- "$o"; done; else rm -f -- "$f"; fi', "foto", card.shotId, (Math.abs(card.rel) * 0.15).toFixed(2)]
                    stdout: SplitParser { onRead: l => { if (l) shot.source = "file://" + l } }
                }
                // posición relativa a la ventana elegida, con vuelta circular
                readonly property int n: win.windows.length
                readonly property real rel: {
                    let r = index - win.current
                    if (r > n / 2) r -= n
                    if (r < -n / 2) r += n
                    return r
                }
                readonly property bool front: rel === 0
                readonly property var hypr: win.hyprOf(modelData)
                readonly property var entry: win.entryFor(modelData)
                // la tarjeta toma la forma de su ventana: nada se estira ni deja franjas
                readonly property real ar: {
                    const z = hypr?.lastIpcObject?.size
                    return z && z[1] > 0 ? z[0] / z[1] : 1.6
                }
                readonly property real shotW: Math.min(flow.maxW, flow.maxH * ar)
                // recién creada, la tarjeta aparece en su lugar (sin resortear desde el borde izquierdo)
                property bool placed: false
                Component.onCompleted: Qt.callLater(() => card.placed = true)
                visible: opacity > 0.01
                z: 10 - Math.abs(rel)
                width: Math.max(320, shotW + Theme.space2 * 2); height: shotW / ar + 40 + Theme.space2
                x: flow.width / 2 - width / 2 + (front ? 0 : Math.sign(rel) * flow.maxW * (0.44 + (Math.abs(rel) - 1) * 0.19))
                y: flow.midY - height / 2
                scale: front ? 1 : 0.8 - (Math.abs(rel) - 1) * 0.07
                // la cuarta ya no se ve: se apaga mientras se corre, en vez de desaparecer de golpe
                opacity: Math.abs(rel) > 3 ? 0 : 1
                Behavior on opacity { enabled: card.placed; NumberAnimation { duration: Motion.release; easing.type: Motion.ambientEasing } }
                Behavior on x { enabled: card.placed; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
                Behavior on scale { enabled: card.placed; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                transform: [Rotation {
                    origin.x: card.width / 2; origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: card.front ? 0 : -Math.sign(card.rel) * 32
                    Behavior on angle { enabled: card.placed; NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                }, Translate { x: (flow.spread - 1) * (card.x - (flow.width - card.width) / 2) * 0.7 }]

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m => { if (m.button === Qt.MiddleButton) win.closeAt(card.index); else { win.current = card.index; win.activate() } }
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.radiusLg
                    color: Theme.isDark ? "#1B2130" : "#F3F6FB"

                    // barra de título: ícono, nombre de la ventana y dónde está si no es a la vista
                    // en las de la derecha va al borde que asoma: a la izquierda la tapa la de adelante
                    Icon { id: ico; x: (card.rel > 0) ? parent.width - width - Theme.space3 : Theme.space3; y: 10; size: 20; themeName: win.iconFor(card.modelData) }
                    Txt {
                        x: (card.rel > 0) ? Theme.space3 : ico.x + ico.width + Theme.space2
                        anchors.verticalCenter: ico.verticalCenter
                        width: parent.width - 84
                        horizontalAlignment: (card.rel > 0) ? Text.AlignRight : Text.AlignLeft
                        text: {
                            const ws = card.hypr?.workspace
                            const at = win.minimized(card.modelData) ? "  ·  minimizada" : ws && ws.id > 0 && ws.id !== Hyprland.focusedWorkspace?.id ? "  ·  Escritorio " + ws.id : ""
                            return (card.modelData.title || AppProc.title(card.entry, card.modelData.appId)) + at
                        }
                        font.pixelSize: Theme.labelSize + 1
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    ClippingRectangle {
                        anchors { top: parent.top; topMargin: 40; bottom: parent.bottom; bottomMargin: Theme.space2; horizontalCenter: parent.horizontalCenter }
                        width: card.shotW
                        radius: Theme.radiusSm
                        color: Theme.sunken(0.35)
                        Icon {
                            anchors.centerIn: parent
                            // en las de los lados, hacia la parte que asoma: al centro la tapaba la de adelante
                            anchors.horizontalCenterOffset: card.front ? 0 : (card.rel < 0 ? -1 : 1) * card.shotW * 0.32
                            visible: shot.opacity < 1
                            themeName: win.iconFor(card.modelData)
                            size: 96
                        }
                        Image {
                            id: shot
                            anchors.fill: parent
                            asynchronous: true; cache: false; smooth: true; mipmap: true
                            retainWhileLoading: true
                            property bool got: false      // al cambiar por la nueva no parpadea
                            onStatusChanged: if (status === Image.Ready) got = true
                            opacity: got ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        }
                    }
                    // las de los lados quedan en penumbra: la elegida es la que resalta
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.isDark ? "#0B0F18" : "#C9D4E4"
                        opacity: card.front ? 0 : Math.min(0.6, 0.18 + (Math.abs(card.rel) - 1) * 0.18)
                        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusLg; color: "transparent"
                    border.width: card.front ? 2 : 1
                    border.color: card.front ? Theme.accentPurple : Theme.smokeBorder
                }
                // cerrar esa ventana, solo en la de adelante
                Rectangle {
                    anchors { top: parent.top; right: parent.right; margins: 6 }
                    width: 28; height: 28; radius: 14
                    visible: card.front
                    color: xArea.containsMouse ? Theme.errorFill : Theme.hoverTint
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Icon { anchors.centerIn: parent; themeName: "window-close-symbolic"; size: 14; tinted: true; color: xArea.containsMouse ? "#FFFFFF" : Theme.textPrimary }
                    MouseArea { id: xArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.closeAt(card.index) }
                }
            }
        }

        // ícono y nombre de la ventana elegida: el ícono monta el borde de la tarjeta, por delante de ella
        Column {
            z: 20
            visible: win.windows.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: flow.midY + (cards.count > win.current ? (cards.itemAt(win.current)?.height ?? 390) : 390) / 2 - 32
            Behavior on y { enabled: win.shown; SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
            spacing: Theme.space3
            Rectangle {
                id: badge
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64; height: 64; radius: 18
                // un saltito al cambiar de ventana
                Connections { target: win; function onCurrentChanged() { if (win.shown) hop.restart() } }
                Hop { id: hop; target: badge }
                color: Theme.accentPurple
                Icon { anchors.centerIn: parent; size: 40; themeName: win.iconFor(win.windows[win.current]) }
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
                    text: { const w = win.windows[win.current]; return w?.appId === "org.quickshell" ? w.title : AppProc.title(win.entryFor(w), w?.appId ?? "") }
                    font.weight: Font.DemiBold
                }
            }
            // un punto por ventana, y la marca se desliza hasta la elegida
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: win.windows.length > 1 && win.windows.length <= 20
                width: win.windows.length * 16; height: 16
                Repeater {
                    model: win.windows.length
                    Item {
                        required property int index
                        x: index * 16; width: 16; height: 16
                        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.textSecondary; opacity: 0.5 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.current = parent.index }
                    }
                }
                Rectangle {
                    x: win.current * 16; anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 6; radius: 3; color: Theme.accentPurple
                    Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: 0.6; epsilon: 0.1 } }
                }
            }
        }

        // leyenda
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - win.bottomZone - height - Theme.space6
            visible: win.windows.length > 0
            width: legend.implicitWidth + Theme.space6 * 2
            height: 40; radius: Theme.radiusMd
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Txt { id: legend; anchors.centerIn: parent; width: implicitWidth; text: win.sticky ? "Flechas o rueda para elegir  ·  Enter abre  ·  Q cierra la ventana  ·  Esc sale" : "Alt + Tab siguiente  ·  Alt + Mayús + Tab anterior  ·  Q cierra la ventana  ·  Esc cancela"; font.pixelSize: Theme.labelSize + 1 }
        }
    }
}
