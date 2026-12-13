import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Apertura de apps al estilo iOS 26: una tarjeta de vidrio con el ícono nace en el
// ícono tocado y crece con un leve rebote hasta el centro, mientras el escritorio se
// oscurece un poco. Cuando Hyprland abre la ventana (o a los 2,5 s) se desvanece y la
// ventana real entra con su propio «popin» elástico (hypr/animations.lua).
// No recibe clics (máscara vacía): nunca tapa nada.
PanelWindow {
    id: win
    WlrLayershell.namespace: "ranitax-launch"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}
    visible: running || veil.opacity > 0.01 || card.opacity > 0.01

    property bool running: false
    property bool opened: false          // Hyprland ya abrió la ventana
    property string icon: ""
    property rect src: Qt.rect(0, 0, 0, 0)
    // destino: una ventana centrada de tamaño razonable
    // (con el tamaño de la pantalla: la capa oculta todavía no tiene el suyo)
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    readonly property rect dst: Qt.rect(sw * 0.22, sh * 0.16, sw * 0.56, sh * 0.64)

    Connections {
        target: Launch
        function onStarted(x, y, w, h, icon) {
            if (win.screen && Quickshell.screens.length > 1 && win.screen !== Quickshell.screens[0]) return
            win.icon = icon
            win.src = Qt.rect(x, y, w, h)
            grow.stop(); fade.stop()
            card.x = x; card.y = y; card.width = w; card.height = h; card.radius = Math.min(w, h) * 0.26
            card.opacity = 1; veil.opacity = 0; ic.scale = 1
            win.running = true; win.opened = false
            grow.start()
            hold.restart()
        }
    }
    // la ventana nueva ya está: la tarjeta cede el lugar
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (win.running && event.name === "openwindow") win.opened = true }
    }
    Timer { id: hold; interval: 2500; onTriggered: win.finish() }
    Timer { id: end; interval: 60; onTriggered: win.finish() }
    // terminado el crecimiento: si la ventana ya está, cede el lugar; si no, espera el evento
    onOpenedChanged: if (opened && !grow.running) end.restart()
    function finish() { if (!running) return; running = false; hold.stop(); grow.stop(); fade.start() }

    // velo: el escritorio se oscurece un poco mientras la app abre
    Rectangle {
        id: veil
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 1)
        opacity: 0
    }

    Rectangle {
        id: card
        opacity: 0
        color: Qt.alpha(Theme.glassElevated, 0.55)
        border.width: 1; border.color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.28 : 0.7)
        // brillo de vidrio arriba
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.0) }
            }
        }
        Icon {
            id: ic
            anchors.centerIn: parent
            themeName: win.icon
            size: Math.max(24, Math.min(win.src.width, win.src.height))
            transformOrigin: Item.Center
        }
    }

    // crece desde el ícono con un leve rebote (OutBack), como el resorte de iOS
    ParallelAnimation {
        id: grow
        NumberAnimation { target: card; property: "x"; to: win.dst.x; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
        NumberAnimation { target: card; property: "y"; to: win.dst.y; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
        NumberAnimation { target: card; property: "width"; to: win.dst.width; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
        NumberAnimation { target: card; property: "height"; to: win.dst.height; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.05 }
        NumberAnimation { target: card; property: "radius"; to: Theme.radiusLg + 6; duration: 460; easing.type: Easing.OutCubic }
        NumberAnimation { target: ic; property: "scale"; to: 1.7; duration: 460; easing.type: Easing.OutCubic }
        NumberAnimation { target: veil; property: "opacity"; to: 0.22; duration: 300; easing.type: Easing.OutCubic }
        onFinished: if (win.opened) end.restart()
    }
    ParallelAnimation {
        id: fade
        NumberAnimation { target: card; property: "opacity"; to: 0; duration: 220; easing.type: Easing.InOutQuad }
        NumberAnimation { target: card; property: "scale"; from: 1; to: 1.04; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: veil; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InOutQuad }
        onFinished: card.scale = 1
    }
}
