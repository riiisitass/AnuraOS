import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import "../theme"
import "../services"

// Un archivo en pequeño: miniatura redondeada de fotos, videos y PDF; si no hay, el ícono de su tipo.
// Las de video y PDF se hacen una vez y quedan en ~/.cache/anura/mini (cambian si cambia el archivo).
Item {
    id: root
    property string path: ""
    property bool dir: false
    property string icon: Paths.icon(path, dir)
    property int size: 48
    readonly property string kind: dir ? "" : icon === "image-x-generic" ? "foto" : icon === "video-x-generic" ? "video" : icon === "application-pdf" ? "pdf" : ""
    readonly property bool ready: pic.status === Image.Ready
    implicitWidth: size + 4; implicitHeight: size

    onPathChanged: Qt.callLater(load)
    Component.onCompleted: load()
    function load() {
        if (kind === "foto") pic.source = Paths.url(path)
        else { pic.source = ""; if (kind) { mini.running = false; mini.running = true } }
    }
    Process {
        id: mini
        command: ["sh", "-c", 'd="${XDG_CACHE_HOME:-$HOME/.cache}/anura/mini"; mkdir -p "$d"
o="$d/$(printf %s "$1 $(stat -c %Y -- "$1")" | md5sum | cut -c1-32)"
if [ ! -s "$o.png" ]; then
  if [ "$2" = pdf ]; then timeout 10 pdftoppm -png -singlefile -scale-to 160 -- "$1" "$o"
  else timeout 15 ffmpegthumbnailer -i "$1" -o "$o.png" -s 160; fi >/dev/null 2>&1
fi
[ -s "$o.png" ] && echo "$o.png"', "mini", root.path, root.kind]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) pic.source = Paths.url(text.trim()) }
    }

    Icon { visible: !root.ready; anchors.centerIn: parent; themeName: root.icon; size: root.size }
    ClippingRectangle {
        visible: root.ready
        anchors.centerIn: parent
        readonly property real k: Math.min(root.width / Math.max(1, pic.implicitWidth), root.height / Math.max(1, pic.implicitHeight))
        width: Math.round(pic.implicitWidth * k); height: Math.round(pic.implicitHeight * k)
        radius: 6
        color: "transparent"
        Image {
            id: pic
            anchors.fill: parent
            sourceSize: Qt.size(root.width * 2, root.height * 2)
            fillMode: Image.PreserveAspectFit
            asynchronous: true; cache: false
        }
        Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22) }
        // los videos se distinguen de las fotos
        Rectangle {
            visible: root.kind === "video"
            anchors.centerIn: parent
            width: 20; height: 20; radius: 10; color: Qt.rgba(0, 0, 0, 0.55)
            Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 10; color: "#FFFFFF"; tinted: true }
        }
    }
}
