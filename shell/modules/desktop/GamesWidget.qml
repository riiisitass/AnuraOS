import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Los últimos juegos de Steam, Heroic y Lutris: un clic los abre.
Item {
    id: root
    required property var win
    property var list: []
    property bool loaded: false
    property double asked: 0
    function load() { if (!proc.running) { asked = Date.now(); proc.running = true } }
    // recién instalados: al acercar el puntero, como mucho una vez por minuto
    readonly property bool near: win.cardHovered
    onNearChanged: if (near && Date.now() - asked > 60000) load()
    Component.onCompleted: load()
    // al terminar una partida cambia el orden
    Connections { target: SystemStatus; function onGameModeChanged() { if (!SystemStatus.gameMode) root.load() } }
    Process {
        id: proc
        command: ["anura-juegos", "recientes"]
        stdout: StdioCollector { onStreamFinished: { try { root.list = JSON.parse(text) } catch (e) { root.list = [] } root.loaded = true } }
    }
    readonly property bool names: win.o("names", true)
    readonly property int n: 4
    Row {
        id: row
        width: parent.width; height: parent.height; spacing: Theme.space3
        Repeater {
            model: root.list.slice(0, root.n)
            Column {
                id: g
                required property var modelData
                width: (row.width - row.spacing * (root.n - 1)) / root.n; spacing: 6
                ClippingRectangle {
                    width: parent.width; height: row.height - (root.names ? 22 : 0); radius: Theme.radiusSm
                    color: Theme.surfaceHighest
                    Image { id: pic; anchors.fill: parent; source: g.modelData.portada ? Paths.url(g.modelData.portada) : ""; sourceSize.width: 200; fillMode: Image.PreserveAspectCrop; asynchronous: true
                            scale: gh.hovered ? 1.05 : 1; Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } } }
                    Icon { visible: pic.status !== Image.Ready; anchors.centerIn: parent; themeName: "applications-games-symbolic"; size: 28; opacity: 0.6 }
                    Rectangle { anchors.centerIn: parent; visible: gh.hovered; width: 36; height: 36; radius: 18; color: "white"
                        Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 16; color: Theme.ink } }
                }
                Txt { visible: root.names; font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: g.modelData.nombre; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                HoverHandler { id: gh; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    // un clic cada 3 s: abrir un juego tarda y los clics repetidos lo lanzaban dos veces
                    property double last: 0
                    onTapped: { if (Date.now() - last < 3000) return; last = Date.now()
                        Notifs.toast("Abriendo " + g.modelData.nombre, "", "applications-games-symbolic"); Quickshell.execDetached(["xdg-open", g.modelData.abrir]) }
                }
            }
        }
    }
    Column {
        visible: root.loaded && root.list.length === 0
        anchors.centerIn: parent; width: parent.width; spacing: Theme.space2
        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "applications-games-symbolic"; size: 32; opacity: 0.5 }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "No hay juegos instalados"; font.weight: Font.DemiBold }
        Txt { font.family: root.win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Los juegos de Steam, Heroic y Lutris aparecerán aquí"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        GlassButton { anchors.horizontalCenter: parent.horizontalCenter; text: "Abrir Steam"
                      onClicked: { Notifs.toast("Abriendo Steam", "", "applications-games-symbolic"); Quickshell.execDetached(["steam"]) } }
    }
}
