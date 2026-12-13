import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Bloqueo al estilo iOS 26: una cortina con el fondo de pantalla y la hora baja desde
// arriba con el borde inferior curvo; al terminar de cubrir la pantalla abre hyprlock
// (que muestra lo mismo, así el paso no se nota). Al desbloquear, la cortina sube y
// descubre el escritorio. Se pide con: qs … ipc call lock now
// (hypridle, el menú de sesión y Personalizar usan eso; si el shell no corre, hyprlock directo).
PanelWindow {
    id: win
    WlrLayershell.namespace: "ranitax-lock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: active
    // mientras baja o sube no deja pasar clics al escritorio
    mask: Region { item: curtain }

    property bool active: false
    readonly property real sh: screen ? screen.height : 1080

    IpcHandler {
        target: "lock"
        function now(): void { win.lock() }
    }
    function lock() {
        if (active || locker.running) return
        active = true
        curtain.y = -sh
        curtain.edge = 64
        down.start()
    }

    Process {
        id: locker
        command: ["sh", "-c", "pidof hyprlock >/dev/null && exit 0; exec hyprlock"]
        onExited: up.start()
    }

    Item {
        id: curtain
        width: win.screen ? win.screen.width : 1920; height: win.sh
        y: -win.sh
        property real edge: 64      // curva del borde inferior mientras se mueve
        clip: true
        Rectangle {
            anchors.fill: parent
            color: Theme.glassBase
            bottomLeftRadius: curtain.edge; bottomRightRadius: curtain.edge
            clip: true
            Image {
                anchors.fill: parent
                source: Wallpaper.source ? "file://" + Wallpaper.source : ""
                sourceSize.width: 1920
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
            }
            // igual que hyprlock (brightness = 0.9)
            Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.1) }
            // la hora en el mismo lugar que hyprlock
            Txt {
                x: 120; y: curtain.height / 2 - 200 - height / 2
                width: implicitWidth
                text: Qt.formatTime(Clock.now, "HH:mm")
                font.pixelSize: 160; font.weight: Font.Bold
                color: "white"
            }
            Txt {
                x: 124; y: curtain.height / 2 - 90 - height / 2
                width: implicitWidth
                text: Clock.longDate
                font.pixelSize: 29
                color: Theme.textSecondary
            }
            // brillo de vidrio en el canto curvo
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; color: Qt.rgba(1, 1, 1, 0.5)
                opacity: curtain.edge > 4 ? 1 : 0
            }
        }
    }

    // baja: rápido al principio, se asienta suave; la curva se aplana al llegar
    ParallelAnimation {
        id: down
        NumberAnimation { target: curtain; property: "y"; to: 0; duration: 480; easing.type: Easing.OutCubic }
        NumberAnimation { target: curtain; property: "edge"; to: 0; duration: 480; easing.type: Easing.InQuad }
        onFinished: locker.running = true
    }
    // sube y descubre el escritorio
    SequentialAnimation {
        id: up
        PauseAnimation { duration: 80 }
        ParallelAnimation {
            NumberAnimation { target: curtain; property: "y"; to: -win.sh; duration: 520; easing.type: Easing.InOutCubic }
            NumberAnimation { target: curtain; property: "edge"; to: 64; duration: 260; easing.type: Easing.OutQuad }
        }
        onFinished: win.active = false
    }
}
