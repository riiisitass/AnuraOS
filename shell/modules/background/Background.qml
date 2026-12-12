import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

// Fondo de pantalla nativo (capa Background), en el mismo proceso que el shell.
// Reemplaza a hyprpaper, que falla en la VM (GBM).
//   RANITAX_WALLPAPER=/ruta/imagen.jpg  para usar otra imagen (fondos en assets/wallpapers/).
PanelWindow {
    id: bg

    property url source: Quickshell.env("RANITAX_WALLPAPER")
        ? "file://" + Quickshell.env("RANITAX_WALLPAPER")
        // Por defecto, Dunas: noche en modo oscuro y día en modo claro (cambia con fundido).
        // Ruta absoluta: Quickshell no deja cargar con rutas relativas fuera de la carpeta del shell.
        : "file://" + Quickshell.shellDir + "/../assets/wallpapers/" + (Theme.isDark ? "dunas-noche.jpg" : "dunas-dia.jpg")

    WlrLayershell.namespace: "ranitax-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "black"

    // Doble Image: al cambiar de fondo, el nuevo entra con fundido (Motion.ambient × 2)
    property bool _a: true
    onSourceChanged: { if (_a) imgB.source = source; else imgA.source = source }

    Image {
        id: imgA
        anchors.fill: parent
        source: bg.source
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(bg.width, bg.height)
        asynchronous: true
        cache: false
        opacity: bg._a ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient * 2; easing.type: Motion.ambientEasing } }
    }
    Image {
        id: imgB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: imgA.sourceSize
        asynchronous: true
        cache: false
        opacity: bg._a ? 0 : 1
        onStatusChanged: if (status === Image.Ready) bg._a = false
        Behavior on opacity { NumberAnimation { duration: Motion.ambient * 2; easing.type: Motion.ambientEasing } }
    }
    Connections {
        target: imgA
        function onStatusChanged() { if (imgA.status === Image.Ready && imgA.source == bg.source) bg._a = true }
    }

    // Clic derecho en el escritorio libre: menú contextual (Frame 7) donde se hizo clic
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        onClicked: m => {
            if (m.button === Qt.RightButton) { Desk.menuAt = Qt.point(m.x, m.y); Overlays.open("desktop-menu") }
            else if (Overlays.active !== "") Overlays.close()
        }
    }
}
