import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Recortes fijados sobre todas las ventanas. Arrastrar mueve, la rueda acerca (con Alt, la opacidad), clic
// derecho copia y doble clic o Esc cierra. Fuera de los recortes los clics pasan a lo de abajo (mask).
PanelWindow {
    id: win
    screen: Stickies.screen ?? Quickshell.screens[0]
    WlrLayershell.namespace: "anura-fijados"
    WlrLayershell.layer: WlrLayer.Overlay
    // toma el teclado solo al hacer clic en un recorte
    WlrLayershell.keyboardFocus: layerKeys.mode
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    property list<Region> regs
    mask: Region { regions: win.regs }
    property int current: -1
    property int top: 1

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Stickies.removeAt(win.current >= 0 && win.current < Stickies.count ? win.current : Stickies.count - 1)
        Repeater {
            id: rep
            model: Stickies.model
            onItemAdded: Qt.callLater(win.collect)
            onItemRemoved: { win.current = -1; Qt.callLater(win.collect) }
            Item {
                id: pin
                required property int index
                required property string path
                required property real px
                required property real py
                required property real pw
                required property real ph
                property real zoom: 1
                property real fade: 1
                property alias region: reg
                x: px; y: py
                width: Math.round(pw * zoom); height: Math.round(ph * zoom)
                Region { id: reg; item: pin }
                // la rueda acerca hacia el puntero
                function setZoom(z, cx, cy) {
                    z = Math.max(0.25, Math.min(4, Math.max(z, 48 / Math.min(pw, ph) * 0.5)))
                    const fx = cx / width, fy = cy / height, w0 = width, h0 = height
                    zoom = z
                    x += (w0 - width) * fx; y += (h0 - height) * fy
                }
                Rectangle {      // sombra corta y borde: se distingue de la ventana que tapa
                    anchors { fill: parent; margins: -1 } radius: 11
                    color: "transparent"; border.width: 1; border.color: win.current === pin.index && pin.activeFocus ? Theme.accentPurple : Qt.alpha(Theme.accentPurple, 0.55)
                }
                ClippingRectangle {
                    anchors.fill: parent
                    radius: 10; color: "transparent"
                    opacity: pin.fade
                    Image {
                        anchors.fill: parent
                        source: Paths.url(pin.path)
                        cache: false; smooth: true; mipmap: pin.zoom < 1
                    }
                }
                HoverHandler { id: hh; cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                DragHandler { id: drag; onActiveChanged: if (active) pin.raise() }
                TapHandler { onTapped: pin.raise(); onDoubleTapped: Stickies.removeAt(pin.index) }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Stickies.copy(pin.index) }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => {
                        // en pasos de rueda: el panel táctil manda fracciones
                        pin.setZoom(pin.zoom * Math.pow(1.1, e.angleDelta.y / 120), e.x, e.y)
                    }
                }
                WheelHandler {      // con Alt, Qt entrega la rueda como horizontal
                    orientation: Qt.Horizontal
                    acceptedModifiers: Qt.AltModifier
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => pin.fade = Math.max(0.2, Math.min(1, pin.fade + e.angleDelta.x / 1200))
                }
                function raise() { win.current = index; z = ++win.top; forceActiveFocus() }
                // al pasar el puntero: opacidad, copiar y cerrar
                Row {
                    anchors { right: parent.right; top: parent.top; margins: 6 }
                    visible: hh.hovered && !drag.active && pin.width > 120 && pin.height > 40
                    spacing: 4
                    Repeater {
                        model: [["display-brightness-symbolic", () => pin.fade = pin.fade > 0.75 ? 0.6 : pin.fade > 0.45 ? 0.35 : 1],
                                ["edit-copy-symbolic", () => Stickies.copy(pin.index)], ["window-close-symbolic", () => Stickies.removeAt(pin.index)]]
                        Rectangle {
                            id: b
                            required property var modelData
                            width: 26; height: 26; radius: 13
                            color: bh.hovered ? Qt.rgba(0, 0, 0, 0.85) : Qt.rgba(0, 0, 0, 0.6)
                            Icon { anchors.centerIn: parent; themeName: b.modelData[0]; size: 14; color: "white" }
                            HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
                            TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: b.modelData[1]() }
                        }
                    }
                }
            }
        }
    }
    function collect() {
        const r = []
        for (let i = 0; i < rep.count; i++) if (rep.itemAt(i)) r.push(rep.itemAt(i).region)
        regs = r
    }
    LayerKeys { id: layerKeys }
}
