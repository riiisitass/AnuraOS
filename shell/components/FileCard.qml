import QtQuick
import Quickshell.Io
import "../theme"
import "../services"

// De qué archivo se habla (Compartir, Convertir): miniatura, nombre y cuánto pesa; con varios, cuántos y el total.
Rectangle {
    id: root
    property var files: []
    property real bytes: 0
    height: 64; radius: Theme.radiusMd
    color: Theme.surfaceHigh
    onFilesChanged: { bytes = 0; Qt.callLater(() => { weigh.running = false; weigh.running = root.files.length > 0 }) }
    Process {
        id: weigh
        command: ["stat", "-L", "-c", "%s", "--"].concat(root.files)
        stdout: StdioCollector { onStreamFinished: root.bytes = text.split("\n").reduce((n, x) => n + (parseInt(x) || 0), 0) }
    }
    FileMini { id: mini; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 40; path: root.files[0] ?? "" }
    Column {
        anchors { left: mini.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
        spacing: 2
        Txt { width: parent.width; elide: Text.ElideMiddle; font.weight: Font.DemiBold; text: root.files.length > 1 ? root.files.length + " archivos" : String(root.files[0] ?? "").split("/").pop() }
        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; text: root.bytes > 0 ? Paths.weight(root.bytes) + (root.files.length > 1 ? " en total" : "") : " " }
    }
}
