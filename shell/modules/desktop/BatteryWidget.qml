import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Baterías a la vista: el equipo, lo conectado por Bluetooth o USB y el celular, cada una en su aro.
Item {
    id: root
    required property var win
    readonly property var list: SystemStatus.batteries.slice(0, win.o("shape", "normal") === "ancho" ? 6 : 4)
    // el celular solo se consulta si está activado y el widget se ve
    Timer { interval: 600000; repeat: true; triggeredOnStart: true; running: Prefs.phone && root.win.onTop && !SystemStatus.gameMode; onTriggered: SystemStatus.refreshPhones() }
    Row {
        anchors.centerIn: parent
        spacing: Math.min(Theme.space6, (root.width - root.list.length * 60) / Math.max(1, root.list.length - 1))
        Repeater {
            model: root.list
            Column {
                id: b
                required property var modelData
                width: 60; spacing: 5
                RingMeter {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 56; line: 5; value: b.modelData.v
                    tint: b.modelData.charging ? Theme.success : b.modelData.v <= 0.15 ? Theme.error : b.modelData.v <= 0.3 ? Theme.warning : Theme.success
                    Icon { anchors.centerIn: parent; themeName: b.modelData.icon; size: 20 }
                    Rectangle {
                        visible: b.modelData.charging
                        anchors { right: parent.right; bottom: parent.bottom } width: 18; height: 18; radius: 9; color: Theme.success
                        Icon { anchors.centerIn: parent; name: "bolt"; size: 11; color: "white" }
                    }
                }
                Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Math.round(b.modelData.v * 100) + " %"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize }
                Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: b.modelData.n; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1; elide: Text.ElideRight }
            }
        }
    }
    Column {
        visible: root.list.length === 0
        anchors.centerIn: parent; width: parent.width; spacing: Theme.space2
        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "battery-good-symbolic"; size: 28; opacity: 0.5 }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Ninguna batería conectada"; font.weight: Font.DemiBold }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Aquí verás audífonos, mouse y celular"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
    }
}
