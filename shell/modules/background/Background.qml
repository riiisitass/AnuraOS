import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

// Fondo de pantalla nativo (capa Background), en el mismo proceso que el shell.
// Reemplaza a hyprpaper, que falla en la VM (GBM).
//   ANURA_WALLPAPER=/ruta/imagen.jpg  fuerza una imagen (si no, la del selector, Super+W).
PanelWindow {
    id: bg

    // Elegido en el selector de fondos (services/Wallpaper.qml); por defecto Dunas:
    // noche en modo oscuro y día en modo claro (cambia con fundido).
    property url source: Paths.url(Wallpaper.source)

    WlrLayershell.namespace: "anura-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    // teclado «a pedido» (Supr, Ctrl+Z sobre los íconos tras un clic en el escritorio), pero no al nacer:
    // Hyprland le daba el foco al crearse y desde ahí ninguna ventana nueva lo recibía hasta un clic
    WlrLayershell.keyboardFocus: keysReady ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    property bool keysReady: false
    Timer { interval: 2000; running: true; onTriggered: bg.keysReady = true }
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    // el mismo tono que GRUB, Plymouth y el inicio de sesión: al entrar, el fondo aparece con fundido sobre él
    // con fondo animado (services/VideoWall.qml) queda transparente: el video de mpvpaper está debajo
    color: VideoWall.playing ? "transparent" : Theme.bootBlack
    // mpvpaper se crea después que esta ventana y en la misma capa, así que quedaría encima y se llevaría
    // los clics del escritorio: al empezar el video esta ventana se vuelve a mostrar para quedar arriba
    property bool remapping: false
    visible: !remapping
    Connections {
        target: VideoWall
        function onPlayingChanged() { if (VideoWall.playing) { bg.remapping = true; remapBack.restart() } }
    }
    Timer { id: remapBack; interval: 120; onTriggered: bg.remapping = false }

    // Doble Image: al cambiar de fondo, el nuevo entra con fundido (Motion.ambient × 2)
    property bool _a: true
    onSourceChanged: { if (_a) imgB.source = source; else imgA.source = source }

    Image {
        id: imgA
        anchors.fill: parent
        source: bg.source
        fillMode: Image.PreserveAspectCrop
        // a los píxeles reales de la pantalla: con escala 125 % o 150 % se decodificaba chico y se veía borroso
        sourceSize: Qt.size(Math.ceil(bg.width * bg.devicePixelRatio), Math.ceil(bg.height * bg.devicePixelRatio))
        asynchronous: true
        cache: false
        opacity: bg._a && status === Image.Ready && !VideoWall.playing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient * 2; easing.type: Motion.ambientEasing } }
    }
    Image {
        id: imgB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: imgA.sourceSize
        asynchronous: true
        cache: false
        opacity: bg._a || VideoWall.playing ? 0 : 1
        onStatusChanged: if (status === Image.Ready) bg._a = false
        Behavior on opacity { NumberAnimation { duration: Motion.ambient * 2; easing.type: Motion.ambientEasing } }
    }
    // terminado el fundido, la imagen que quedó oculta se suelta: un fondo decodificado menos en memoria (~7 MB a 1080p)
    on_AChanged: freeHidden.restart()
    Timer { id: freeHidden; interval: Motion.ambient * 2 + 200; onTriggered: { if (bg._a) imgB.source = ""; else imgA.source = "" } }
    Connections {
        target: imgA
        function onStatusChanged() { if (imgA.status === Image.Ready && imgA.source == bg.source) bg._a = true }
    }

    // archivos arrastrados desde Archivos u otra ventana (sobre los íconos los recibe DesktopIcons)
    DropArea {
        anchors.fill: parent
        onEntered: d => Desk.dragOver(d, d.x, d.y)
        onPositionChanged: d => Desk.dragOver(d, d.x, d.y)
        onExited: Desk.extDrag = null
        onDropped: d => Desk.dropIn(d, d.x, d.y)
    }

    // Clic derecho en el escritorio libre: menú contextual (Frame 7) donde se hizo clic
    // Izquierdo sin mover: deselecciona los íconos. Izquierdo arrastrando: recuadro de selección.
    MouseArea {
        id: bgMouse
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        focus: true
        property point p0
        property bool banding: false
        property bool banded: false      // el clic que cierra un recuadro no deselecciona
        onPressed: m => {
            p0 = Qt.point(m.x, m.y); banding = false; banded = false
            if (m.button === Qt.LeftButton) bgMouse.forceActiveFocus()
        }
        onPositionChanged: m => {
            if (!(m.buttons & Qt.LeftButton)) return
            if (!banding && Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 6) {
                banding = true; banded = true; Desk.bandStarted(m.modifiers & Qt.ControlModifier)
            }
            if (banding) Desk.band = { x: Math.min(p0.x, m.x), y: Math.min(p0.y, m.y), width: Math.abs(m.x - p0.x), height: Math.abs(m.y - p0.y), add: !!(m.modifiers & Qt.ControlModifier) }
        }
        onReleased: { if (banding) { banding = false; Desk.band = null } }
        onClicked: m => {
            if (m.button === Qt.RightButton) { Desk.menuAt = Qt.point(m.x, m.y); Overlays.open("desktop-menu") }
            else if (Overlays.active !== "") Overlays.close()
            else if (!banded) Desk.bandStarted(false)
        }
        // Supr, F2, Enter, flechas y Ctrl+A con el escritorio enfocado: a los íconos
        Keys.onPressed: e => Desk.iconKey(e.key, e.modifiers)
    }
    Rectangle {
        visible: Desk.band !== null
        x: Desk.band?.x ?? 0; y: Desk.band?.y ?? 0
        width: Desk.band?.width ?? 0; height: Desk.band?.height ?? 0
        radius: Theme.radiusXs
        color: Qt.alpha(Theme.accentPurple, 0.16)
        border.width: 1; border.color: Qt.alpha(Theme.accentPurple, 0.75)
    }
}
