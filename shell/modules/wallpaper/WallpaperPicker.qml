import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Selector de fondos (Figma Frame 20): carrusel 3D con el fondo elegido al
// frente; arriba, acentos de color y pestañas Imágenes / Videos; abajo, el
// nombre, Oscuro / Claro y «Colores del fondo». Tab / flechas mueven,
// Enter aplica, Esc sale. Super + W lo abre.
OverlayWindow {
    id: win
    name: "wallpapers"

    property int current: 0
    property int tab: 0
    readonly property var items: tab === 0 ? Wallpaper.list : VideoWall.list
    readonly property int cw: 640
    readonly property int ch: 360
    function inUse(w) { return w.thumb !== undefined ? VideoWall.video === w.path : VideoWall.video === "" && w.path === Wallpaper.source }
    // la lista cambió (una foto nueva) o se pasó a videos: al que está en uso
    function toCurrent() { const i = items.findIndex(inUse); current = i >= 0 ? i : 0 }
    // la búsqueda de fotos termina con el selector ya abierto: si ya pasaste a otra, se queda en esa
    property string at: ""
    function go(i) { current = i; at = items[i]?.path ?? "" }
    onItemsChanged: { const i = at !== "" ? items.findIndex(w => w.path === at) : -1; if (i >= 0) current = i; else toCurrent() }
    readonly property int n: items.length

    onOpenChanged: if (open) {
        at = ""
        Wallpaper.rescan(); VideoWall.rescan()
        tab = VideoWall.video !== "" ? 1 : 0
        toCurrent()
    }
    function move(step) { if (n) go((current + step + n) % n) }
    function apply() { if (n) { const w = items[current]; if (w.thumb !== undefined) VideoWall.use(w.path); else Wallpaper.set(w.path) } }

    onKeyPressed: event => {
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) { move(1); event.accepted = true }
        else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) { move(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { apply(); event.accepted = true }
    }

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.55) }

    Item {
        id: stage
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        readonly property real cy: height / 2 - 30

        // ── Barra superior: acentos + pestañas ──
        GlassPanel {
            id: topBar
            elevated: true
            blockInput: true
            radius: Theme.radiusLg
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.topZone + Theme.space6
            width: topRow.implicitWidth + Theme.space4 * 2
            height: 52
            Row {
                id: topRow
                anchors.centerIn: parent
                spacing: Theme.space3
                Repeater {
                    model: Theme.accents
                    Rectangle {
                        required property string modelData
                        readonly property bool on: !Wallpaper.accentFromWallpaper && Qt.colorEqual(Theme.accentPurple, modelData)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24; height: 24; radius: 12
                        color: modelData
                        border.width: on ? 2 : 0
                        border.color: "white"
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.setAccent(modelData) }
                    }
                }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: tabsRow.implicitWidth + 6; height: 34; radius: Theme.radiusXs + 2
                    color: Theme.surfaceHigh
                    Row {
                        id: tabsRow
                        anchors.centerIn: parent
                        Repeater {
                            model: ["Imágenes", "Videos"]
                            Rectangle {
                                required property string modelData
                                required property int index
                                width: tt.implicitWidth + Theme.space4 * 2; height: 28; radius: Theme.radiusXs
                                color: win.tab === index ? Theme.tonalContainer : "transparent"
                                Txt { id: tt; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium; color: win.tab === index ? Theme.inkOnTonal : Theme.textSecondary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.tab = index }
                            }
                        }
                    }
                }
            }
        }

        // ── Carrusel ──
        Repeater {
            model: win.items
            Item {
                id: card
                required property var modelData
                required property int index
                readonly property real rel: {
                    let r = index - win.current
                    if (r > win.n / 2) r -= win.n
                    if (r < -win.n / 2) r += win.n
                    return r
                }
                readonly property bool front: rel === 0
                visible: Math.abs(rel) <= 3
                z: 10 - Math.abs(rel)
                width: win.cw; height: win.ch
                x: stage.width / 2 - width / 2 + (front ? 0 : Math.sign(rel) * (400 + (Math.abs(rel) - 1) * 180))
                y: stage.cy - height / 2 - (front ? 0 : 20 + (Math.abs(rel) - 1) * 26)
                scale: front ? 1 : 0.68 - (Math.abs(rel) - 1) * 0.08
                opacity: front ? 1 : 0.95 - (Math.abs(rel) - 1) * 0.2
                Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
                Behavior on y { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.5 } }
                Behavior on scale { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                transform: Rotation {
                    origin.x: card.width / 2; origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: card.front ? 0 : -Math.sign(card.rel) * 28
                    Behavior on angle { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                }

                // halo del elegido
                Rectangle {
                    visible: card.front
                    anchors.fill: parent; anchors.margins: -7
                    radius: Theme.radiusLg + 7
                    color: "transparent"
                    border.width: 3
                    border.color: Theme.accentPurple
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.radiusLg
                    color: Theme.sunken(0.4)
                    Image {
                        anchors.fill: parent
                        // solo se cargan las que se ven
                        source: card.visible ? Paths.url(card.modelData.thumb ?? card.modelData.path) : ""
                        sourceSize.width: win.cw * Screen.devicePixelRatio
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // profundidad: las tarjetas laterales se oscurecen según la distancia al centro
                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                        opacity: card.front ? 0 : Math.min(0.55, 0.22 + (Math.abs(card.rel) - 1) * 0.12)
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    }
                    // al pasar el mouse, un reflejo de luz cruza la tarjeta en diagonal
                    Rectangle {
                        id: shine
                        width: parent.width * 0.3; height: parent.height * 2
                        y: -parent.height / 2; x: -width * 2
                        rotation: 20
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: Qt.alpha("white", 0.22) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                        NumberAnimation on x {
                            id: sweep; running: false
                            from: -shine.width * 1.5; to: shine.parent.width + shine.width
                            duration: Motion.pulse; easing.type: Easing.OutCubic
                        }
                    }
                    // «En uso» en el fondo actual
                    Rectangle {
                        visible: win.inUse(card.modelData)
                        anchors { top: parent.top; right: parent.right; margins: Theme.space3 }
                        width: inUse.implicitWidth + Theme.space3 * 2; height: 26; radius: 13
                        color: Qt.alpha("black", 0.45); border.width: 1; border.color: Qt.alpha("white", 0.3)
                        Row {
                            id: inUse
                            anchors.centerIn: parent; spacing: Theme.space1
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "emblem-ok-symbolic"; size: 12; color: "white" }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "En uso"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                        }
                    }
                }
                TapHandler { onTapped: card.front ? win.apply() : win.go(card.index) }
                HoverHandler { onHoveredChanged: if (hovered) sweep.restart() }
            }
        }
        Column {
            visible: win.n === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.cy - height / 2
            spacing: Theme.space3
            Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "video-x-generic-symbolic"; size: 48; color: "white" }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; color: "white"; text: VideoWall.scanning ? "Buscando videos…" : "Todavía no tienes fondos animados"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
        }
        // la rueda pasa de uno en uno
        WheelHandler {
            property double last: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => { const d = e.angleDelta.y || -e.angleDelta.x; if (Date.now() - last < 140 || d === 0) return; last = Date.now(); win.move(d < 0 ? 1 : -1) }
        }

        // nombre del fondo elegido
        Rectangle {
            visible: win.n > 0
            anchors.horizontalCenter: parent.horizontalCenter
            // entero dentro de la imagen: a caballo del borde, la línea azul lo cruzaba
            y: stage.cy + win.ch / 2 - height - Theme.space4
            z: 20
            width: wnRow.implicitWidth + Theme.space6 * 2
            Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            height: 38; radius: 19
            color: Qt.alpha(Theme.glassBase, Prefs.solid ? 1 : 0.82)
            border.width: 1; border.color: Theme.panelBorder
            // nombre y en qué lugar de la colección va
            Row {
                id: wnRow; anchors.centerIn: parent; spacing: Theme.space2
                Txt { id: wn; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, win.cw * 0.6); text: win.items[win.current]?.name ?? ""; font.weight: Font.DemiBold }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Theme.separator }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: (win.current + 1) + " de " + win.n; color: Theme.textPrimary; opacity: 0.75; font.pixelSize: Theme.labelSize }
            }
        }

        // ── Oscuro / Claro + Colores del fondo ──
        GlassPanel {
            elevated: true
            blockInput: true
            radius: Theme.radiusLg
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.cy + win.ch / 2 + 36
            width: optRow.implicitWidth + Theme.space4 * 2
            height: 52
            Row {
                id: optRow
                anchors.centerIn: parent
                spacing: Theme.space4
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: modeRow.implicitWidth + 6; height: 34; radius: Theme.radiusXs + 2
                    color: Theme.surfaceHigh
                    Row {
                        id: modeRow
                        anchors.centerIn: parent
                        Repeater {
                            model: ["Oscuro", "Claro"]
                            Rectangle {
                                required property string modelData
                                required property int index
                                readonly property bool on: Theme.isDark === (index === 0)
                                width: ml.implicitWidth + Theme.space4 * 2; height: 28; radius: Theme.radiusXs
                                color: on ? Theme.tonalContainer : "transparent"
                                Txt { id: ml; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium; color: parent.on ? Theme.inkOnTonal : Theme.textSecondary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ThemeFade.set(index === 0) }
                            }
                        }
                    }
                }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.space3
                    Rectangle {
                        id: sw
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40; height: 22; radius: 11
                        color: Wallpaper.accentFromWallpaper ? Theme.accentPurple : Theme.pressTint
                        Rectangle {
                            width: 16; height: 16; radius: 8; color: "white"
                            anchors.verticalCenter: parent.verticalCenter
                            x: Wallpaper.accentFromWallpaper ? parent.width - width - 3 : 3
                            Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.setAccentFromWallpaper(!Wallpaper.accentFromWallpaper) }
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Colores del fondo"; font.weight: Font.Medium }
                }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
                GlassButton {
                    anchors.verticalCenter: parent.verticalCenter
                    themeIcon: "list-add-symbolic"; text: win.tab === 0 ? "Agregar foto…" : "Agregar video…"
                    onClicked: { Overlays.close(); Wallpaper.choose(win.tab === 1) }
                }
            }
        }

        // leyenda en cápsula de vidrio (como en Alt+Tab): sobre la cortina oscura, la tinta del modo claro no se leía
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - win.bottomZone - Theme.space6 - height
            visible: y >= stage.cy + win.ch / 2 + 36 + 52 + Theme.space2     // en pantallas bajas no cabe debajo de los controles
            width: legend.implicitWidth + Theme.space6 * 2
            height: 36; radius: 18
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Txt {
                id: legend
                anchors.centerIn: parent
                width: implicitWidth
                text: "Flechas o rueda para pasar  ·  Enter o clic para usar  ·  Esc para salir"
                color: Theme.textPrimary; opacity: 0.8
                font.pixelSize: Theme.labelSize + 1
            }
        }
    }
}
