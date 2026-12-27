import QtQuick
import Quickshell.Io
import "../../theme"
import "../../components"

// Lo que se está bajando y subiendo ahora, con el último medio minuto dibujado. Solo mide con el panel abierto.
Row {
    id: net
    property bool live: false
    property string dev: ""
    property var down: []
    property var up: []
    property real _rx: -1
    property real _tx: -1
    spacing: Theme.space2
    onDevChanged: { down = []; up = []; _rx = -1; meter.running = false; again.restart() }
    onLiveChanged: { _rx = -1; again.restart() }
    Timer { id: again; interval: 60; onTriggered: meter.running = net.live && net.dev !== "" }
    function rate(b) {
        const n = b >= 1e6 ? (b / 1e6).toFixed(b >= 1e7 ? 0 : 1) + " MB/s" : Math.round(b / 1000) + " KB/s"
        return n.replace(".", ",")
    }
    Process {
        id: meter
        command: ["sh", "-c", "cd \"/sys/class/net/$1/statistics\" || exit; while read -r a < rx_bytes && read -r b < tx_bytes; do echo \"$a $b\"; sleep 1; done", "sh", net.dev]
        stdout: SplitParser {
            onRead: l => {
                const f = l.split(" ").map(Number)
                if (net._rx >= 0) {
                    net.down = net.down.concat(Math.max(0, f[0] - net._rx)).slice(-30)
                    net.up = net.up.concat(Math.max(0, f[1] - net._tx)).slice(-30)
                }
                net._rx = f[0]; net._tx = f[1]
            }
        }
    }
    Repeater {
        model: [ { t: "Bajando", up: false }, { t: "Subiendo", up: true } ]
        Rectangle {
            id: tile
            required property var modelData
            readonly property var hist: modelData.up ? net.up : net.down
            readonly property color ink: modelData.up ? Theme.accentCyan : Theme.accentPurple
            width: (net.width - net.spacing) / 2; height: 62
            radius: Theme.radiusSm; color: Theme.cardFill
            Canvas {
                id: cv
                anchors { fill: parent; topMargin: 30; bottomMargin: 6; leftMargin: 8; rightMargin: 8 }
                readonly property var h: tile.hist
                readonly property color c: tile.ink
                onHChanged: requestPaint()
                onCChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d"); g.reset()
                    if (h.length < 2) return
                    // piso de 50 KB/s: sin él, el goteo normal de la red parecía una descarga enorme
                    const top = Math.max(50000, ...h), px = i => width - (h.length - 1 - i) * width / 29, py = i => height - 1.5 - h[i] / top * (height - 3)
                    g.beginPath(); g.moveTo(px(0), py(0))
                    for (let i = 1; i < h.length; i++) g.lineTo(px(i), py(i))
                    g.strokeStyle = c; g.lineWidth = 1.5; g.lineJoin = "round"; g.stroke()
                    g.lineTo(width, height); g.lineTo(px(0), height); g.closePath()
                    g.fillStyle = Qt.alpha(c, 0.16); g.fill()
                }
            }
            Txt { x: Theme.space3; y: 8; width: implicitWidth; text: tile.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            Txt { anchors { right: parent.right; rightMargin: Theme.space3 } y: 7; width: implicitWidth
                  text: tile.hist.length ? net.rate(tile.hist[tile.hist.length - 1]) : "—"; font.weight: Font.DemiBold; font.pixelSize: Theme.labelSize + 1; font.features: { "tnum": 1 } }
        }
    }
}
