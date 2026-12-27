import QtQuick
import Quickshell
import Quickshell.Widgets
import "../theme"
import "../services"

// El escritorio en pequeño, con cada widget en su lugar. Sin `profile`, el de ahora; con él, un conjunto guardado.
Rectangle {
    id: map
    property var profile: null
    property string hot: ""            // widget que se destaca
    readonly property real sw: Quickshell.screens[0]?.width ?? 1920
    readonly property real sh: Quickshell.screens[0]?.height ?? 1080
    readonly property real k: width / sw
    height: Math.round(width * sh / sw)
    radius: Theme.radiusSm
    color: Theme.surfaceHigh
    ClippingRectangle { anchors.fill: parent; radius: map.radius; color: "transparent"
        Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 640; fillMode: Image.PreserveAspectCrop; asynchronous: true } }
    Rectangle { anchors.fill: parent; radius: map.radius; color: Qt.rgba(0, 0, 0, 0.18); border.width: 1; border.color: Theme.innerBorder }
    // barra y dock, para ubicarse
    Rectangle { x: parent.width * 0.02; y: 3; width: parent.width * 0.96; height: Math.max(2, 34 * map.k); radius: height / 2; color: Qt.rgba(0, 0, 0, 0.35) }
    Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 } width: parent.width * 0.3; height: Math.max(3, 60 * map.k); radius: height / 2.6; color: Qt.rgba(0, 0, 0, 0.35) }
    Repeater {
        model: Desk.boxesOf(map.profile)
        Rectangle {
            id: bx
            required property var modelData
            readonly property int n: modelData.n ?? 1
            readonly property bool lit: map.hot === modelData.id
            // guardado con otra resolución: el escritorio lo arrima al borde, y el mapa también
            x: Math.max(0, Math.min(map.sw - 16 - modelData.w, modelData.x)) * map.k; y: Math.max(0, Math.min(map.sh - 16 - modelData.h, modelData.y)) * map.k
            width: Math.max(8, modelData.w * map.k); height: Math.max(6, modelData.h * map.k)
            radius: Math.min(height / 2, Math.max(3, 24 * map.k))
            color: lit ? Theme.accentSolid : Qt.rgba(1, 1, 1, 0.82)
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            // una pila: asoman las de atrás y dice cuántas son
            Repeater { model: Math.min(2, bx.n - 1)
                Rectangle { required property int index
                    z: -1; anchors.horizontalCenter: parent.horizontalCenter; y: bx.height + index * 3; width: bx.width - (index + 1) * 8; height: 2; radius: 1; color: bx.color; opacity: 0.75 - index * 0.25 } }
            Rectangle { visible: bx.n > 1 && map.width > 200; anchors { right: parent.right; top: parent.top; margins: -5 } width: 16; height: 16; radius: 8; color: Theme.accentSolid
                Txt { anchors.centerIn: parent; width: implicitWidth; text: bx.n; color: "white"; font.pixelSize: 10; font.weight: Font.Bold } }
            Icon { anchors.centerIn: parent; visible: size >= 7; size: Math.min(18, Math.floor(Math.min(parent.width, parent.height) * 0.6))
                   themeName: Desk.info(parent.modelData.id)?.icon ?? ""; tinted: true; color: parent.lit ? "white" : "#1B2230" }
        }
    }
}
