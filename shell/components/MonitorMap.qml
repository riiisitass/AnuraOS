import QtQuick
import Quickshell.Widgets
import "../theme"
import "../services"

// Las pantallas conectadas, dibujadas a escala y en su sitio, con el fondo puesto. Tocar una la elige.
Item {
    id: map
    property string current: ""
    signal picked(string name)
    readonly property var boxes: Monitors.list.map(m => Monitors.box(m))
    readonly property real x0: Math.min(...boxes.map(b => b.x))
    readonly property real y0: Math.min(...boxes.map(b => b.y))
    readonly property real sw: Math.max(1, Math.max(...boxes.map(b => b.x + b.w)) - x0)
    readonly property real sh: Math.max(1, Math.max(...boxes.map(b => b.y + b.h)) - y0)
    // sin pantallas todavía, 0: con la lista vacía sw valía 1 y la escala salía 184; al llegar la lista se pedía una
    // imagen de 353274×198714 y el equipo se quedaba sin memoria
    readonly property real k: boxes.length ? Math.max(0, Math.min((width - 40) / sw, (height - 26) / sh)) : 0
    height: 210
    Repeater {
        model: Monitors.list
        Item {
            id: mon
            required property var modelData
            readonly property var b: Monitors.box(modelData)
            readonly property bool sel: modelData.name === map.current
            x: (map.width - map.sw * map.k) / 2 + (b.x - map.x0) * map.k + 3
            y: (map.height - 18 - map.sh * map.k) / 2 + (b.y - map.y0) * map.k + 3
            width: Math.max(40, Math.min(map.width, b.w * map.k - 6)); height: Math.max(30, Math.min(map.height, b.h * map.k - 6))
            Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            // pie: solo con una pantalla; con varias estorbaría a la de abajo
            Rectangle { visible: Monitors.list.length === 1; anchors { top: parent.bottom; horizontalCenter: parent.horizontalCenter } width: 34; height: 12; color: Qt.alpha(Theme.textPrimary, 0.16) }
            Rectangle { visible: Monitors.list.length === 1; anchors { top: parent.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter } width: 96; height: 4; radius: 2; color: Qt.alpha(Theme.textPrimary, 0.22) }
            ClippingRectangle {
                id: face
                anchors.fill: parent; radius: 10; color: Theme.surfaceHigh
                Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 640; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.44) }
                Column {
                    anchors.centerIn: parent; width: face.width - 12; spacing: 2
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; color: "white"; font.weight: Font.DemiBold; text: Monitors.title(mon.modelData) }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; color: Qt.rgba(1, 1, 1, 0.88); font.pixelSize: Theme.labelSize
                          text: mon.modelData.width + " × " + mon.modelData.height + " · " + Math.round(mon.modelData.refreshRate) + " Hz" }
                }
            }
            Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: mon.sel && Monitors.list.length > 1 ? 2 : 1
                        border.color: mon.sel && Monitors.list.length > 1 ? Theme.accentPurple : Qt.alpha(Theme.textPrimary, 0.25) }
            MouseArea { anchors.fill: parent; enabled: Monitors.list.length > 1; cursorShape: Qt.PointingHandCursor; onClicked: map.picked(mon.modelData.name) }
            KeyArea { visible: Monitors.list.length > 1; radius: 10; name: Monitors.title(mon.modelData); onActivated: map.picked(mon.modelData.name) }
        }
    }
}
