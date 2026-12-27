import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Marco de foto: la elegida en Archivos («Poner en el marco de foto») o las de la carpeta Imágenes, que rotan.
Item {
    id: root
    required property var win
    readonly property string chosen: win.o("path", "")
    property var list: []
    property int at: 0
    property int fails: 0             // fotos seguidas que no se pudieron abrir
    readonly property string current: list.length ? list[at % list.length] : ""
    function next() { if (list.length > 1) at = (at + 1) % list.length }
    // callLater: al cambiar la carpeta, el comando todavía tenía la anterior
    function rescan() { scan.running = false; scan.running = true }
    onChosenChanged: Qt.callLater(rescan)
    Component.onCompleted: Qt.callLater(rescan)
    Process {
        id: scan
        // una carpeta: hasta 300 fotos en orden al azar; una foto: solo esa
        command: ["sh", "-c", 'p="$1"; [ -e "$p" ] || p=$(xdg-user-dir PICTURES 2>/dev/null); [ -f "$p" ] && { printf "%s\\n" "$p"; exit; }; [ -d "$p" ] && [ "$p" != "$HOME" ] || p="$HOME/Imágenes"; find "$p" -maxdepth 3 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) 2>/dev/null | shuf -n 300', "fotos", root.chosen]
        stdout: StdioCollector { onStreamFinished: { root.list = text.split("\n").filter(l => l); root.at = 0; root.fails = 0 } }
    }
    Timer { interval: Math.max(1, root.win.o("every", 1)) * 3600000; repeat: true; running: root.win.o("every", 1) > 0 && root.list.length > 1 && root.win.onTop; onTriggered: root.next() }

    ClippingRectangle {
        // la foto ocupa la tarjeta entera, con un borde parejo
        x: -Theme.space6 + 8; y: x
        width: parent.width - x * 2; height: parent.height - y * 2
        radius: Theme.radiusLg - 6; color: "transparent"
        Image {
            id: pic
            anchors.fill: parent
            source: root.current ? Paths.url(root.current) : ""
            sourceSize: Qt.size(Math.ceil(width * root.win.sz * root.win.devicePixelRatio), 0)
            fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; autoTransform: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
            // una foto dañada se salta; si fallan todas, se deja de intentar
            onStatusChanged: {
                if (status === Image.Ready) root.fails = 0
                else if (status === Image.Error) { if (++root.fails < root.list.length) Qt.callLater(root.next); else root.list = [] }
            }
        }
        // siguiente foto
        Rectangle {
            visible: root.win.cardHovered && root.list.length > 1
            anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space2 }
            width: 32; height: 32; radius: 16; color: Theme.menuSmoke
            Icon { anchors.centerIn: parent; themeName: "go-next-symbolic"; size: 14 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.next() }
        }
    }
    Column {
        visible: root.current === ""
        anchors.centerIn: parent; width: parent.width; spacing: Theme.space2
        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "image-x-generic-symbolic"; size: 36; opacity: 0.5 }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "No hay fotos"; font.weight: Font.DemiBold }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
              text: "Guarda fotos en Imágenes o, en Archivos, haz clic derecho y selecciona «Poner en el marco de foto»" }
    }
}
