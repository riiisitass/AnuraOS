pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// OSD de volumen y brillo: decide qué mostrar y por cuánto tiempo. Lo dibuja la isla central de la barra; si está
// tapada, la píldora del borde (modules/osd/Osd.qml).
Singleton {
    id: root
    property string kind: "volume"     // "volume" | "brightness" | "mic"
    property real value: 0
    property bool muted: false
    property bool showing: false
    property bool islandAvailable: false   // la isla central está visible: el OSD va ahí
    readonly property bool pill: showing && !islandAvailable
    property bool _ready: false             // ignora los valores del arranque

    function show(k, v, m) {
        kind = k; value = Math.max(0, Math.min(1, v)); muted = !!m
        showing = true
        hideTimer.restart()
    }
    function showBrightness() { brightnessProc.running = true }

    Connections {
        target: SystemStatus
        function onVolumeChanged() { if (root._ready) root.show("volume", SystemStatus.volume, SystemStatus.muted) }
        function onMutedChanged() { if (root._ready) root.show("volume", SystemStatus.volume, SystemStatus.muted) }
        // el micrófono solo avisa al silenciarlo o activarlo (tecla o botón), no al cambiar de micrófono
        function onMicMutedChanged() { if (root._ready && SystemStatus.hasMic && root._mic === SystemStatus._source) root.show("mic", 1, SystemStatus.micMuted); root._mic = SystemStatus._source }
        function on_SourceChanged() { root._mic = null; micSettle.restart() }
    }
    property var _mic: null
    Timer { id: micSettle; interval: 1000; running: true; onTriggered: root._mic = SystemStatus._source }
    Timer { interval: 2000; running: true; onTriggered: root._ready = true }
    Timer { id: hideTimer; interval: 1800; onTriggered: root.showing = false }

    // brightnessctl -m → "dispositivo,clase,actual,porcentaje%,máximo"
    Process {
        id: brightnessProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                if (f.length >= 4) root.show("brightness", parseInt(f[3]) / 100, false)
            }
        }
    }
}
