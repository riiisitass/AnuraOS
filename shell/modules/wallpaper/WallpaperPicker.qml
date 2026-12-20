import QtQuick
import Quickshell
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
    readonly property var items: Wallpaper.list
    readonly property int n: items.length

    onOpenChanged: if (open) {
        Wallpaper.rescan()
        const i = items.findIndex(w => w.path === Wallpaper.source)
        current = i >= 0 ? i : 0
    }
    function move(step) { if (n) current = (current + step + n) % n }
    function apply() { if (n) Wallpaper.set(items[current].path) }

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
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.borderSpecular }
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
            model: win.tab === 0 ? win.items : []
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
                width: 520; height: 330
                x: stage.width / 2 - width / 2 + (front ? 0 : Math.sign(rel) * (300 + (Math.abs(rel) - 1) * 170))
                y: stage.cy - height / 2 - (front ? 0 : 20 + (Math.abs(rel) - 1) * 26)
                scale: front ? 1 : 0.68 - (Math.abs(rel) - 1) * 0.08
                opacity: front ? 1 : 0.92 - (Math.abs(rel) - 1) * 0.18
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
                    anchors.fill: parent; anchors.margins: -6
                    radius: Theme.radiusLg + 6
                    color: "transparent"
                    border.width: 6
                    border.color: Qt.alpha(Theme.accentPurple, 0.35)
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusLg
                    color: (Theme.isDark ? Qt.rgba(0, 0, 0, 0.4) : Theme.surfaceHigh)
                    border.width: card.front ? 2 : 1
                    border.color: card.front ? Theme.accentPurple : Theme.borderSpecular
                    clip: true
                    Image {
                        anchors.fill: parent; anchors.margins: parent.border.width
                        source: "file://" + card.modelData.path
                        sourceSize: Qt.size(520, 330)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // profundidad: las tarjetas laterales se oscurecen según la distancia al centro
                    Rectangle {
                        anchors.fill: parent; radius: parent.radius
                        color: "black"
                        opacity: card.front ? 0 : Math.min(0.55, 0.22 + (Math.abs(card.rel) - 1) * 0.12)
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    }
                    // brillo de vidrio arriba
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.border.width }
                        height: parent.height * 0.35; radius: parent.radius
                        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha("white", 0.12) } GradientStop { position: 1; color: "transparent" } }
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
                            duration: 650; easing.type: Easing.OutCubic
                        }
                    }
                    // «En uso» en el fondo actual
                    Rectangle {
                        visible: Wallpaper.baseName(card.modelData.path) === Wallpaper.baseName(Wallpaper.source)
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
                TapHandler { onTapped: card.front ? win.apply() : (win.current = card.index) }
                HoverHandler { onHoveredChanged: if (hovered) sweep.restart() }
            }
        }
        // Videos: aún sin soporte
        Column {
            visible: win.tab === 1
            anchors.centerIn: parent
            spacing: Theme.space2
            Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "video-x-generic-symbolic"; size: 48; color: Theme.textSecondary }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Fondos animados, muy pronto"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Por ahora solo imágenes"; color: Theme.textSecondary }
        }

        // nombre del fondo elegido
        Rectangle {
            visible: win.tab === 0 && win.n > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.cy + 330 / 2 - height / 2
            z: 20
            width: wnRow.implicitWidth + Theme.space6 * 2
            Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            height: 38; radius: 19
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            // nombre y en qué lugar de la colección va
            Row {
                id: wnRow; anchors.centerIn: parent; spacing: Theme.space2
                Txt { id: wn; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: win.n ? win.items[win.current].name : ""; font.weight: Font.DemiBold }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Theme.borderSpecular }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: (win.current + 1) + " de " + win.n; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            }
        }

        // ── Oscuro / Claro + Colores del fondo ──
        GlassPanel {
            elevated: true
            blockInput: true
            radius: Theme.radiusLg
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.cy + 330 / 2 + 36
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
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.isDark = index === 0 }
                            }
                        }
                    }
                }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.borderSpecular }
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
            }
        }

        // leyenda en cápsula de vidrio (como en Alt+Tab): sobre la cortina oscura, la tinta del modo claro no se leía
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - win.bottomZone - Theme.space6 - height
            width: legend.implicitWidth + Theme.space6 * 2
            height: 36; radius: 18
            color: Theme.glassElevated
            border.width: 1; border.color: Theme.borderSpecular
            Txt {
                id: legend
                anchors.centerIn: parent
                width: implicitWidth
                text: "Tab siguiente  ·  Shift+Tab anterior  ·  Enter aplicar  ·  Esc salir"
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }
        }
    }
}
