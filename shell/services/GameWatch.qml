pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."

// Modo Juego automático: se activa al abrir un juego (Steam, Proton, Lutris, Heroic, gamescope, emuladores;
// también en ventana y nativos) y se apaga al cerrar el último. Mientras dura, anura-fondo congela las apps
// de fondo y las aparta de los mejores núcleos.
// Todo cuelga de los eventos de Hyprland (sin sondeo). Si el usuario activó Modo Juego a mano, no se toca.
Singleton {
    id: root
    property bool _auto: false        // lo encendió este servicio
    property bool _seen: false        // ya se atendió el juego abierto: si el usuario apaga el modo, no se insiste
    property bool coresUseful: false  // procesador híbrido o de dos bloques: vale la pena repartir núcleos

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            // al cerrar una ventana: si ya no queda ningún programa de Windows abierto, cierra el
            // wineserver que quedó huérfano (si no, el juego a veces no vuelve a abrir)
            if (ev.name === "closewindow")
                orphan.restart()
            if (Prefs.autoGameMode && ["openwindow", "closewindow", "fullscreen"].includes(ev.name)) {
                // al cerrar se espera más: muchos juegos cierran su lanzador antes de abrir la ventana buena
                look.interval = ev.name === "closewindow" ? 3000 : 600
                look.restart()
            }
            if (SystemStatus.gameMode && ev.name === "activewindowv2") root.background()
        }
    }
    // una sola vez, 5 s después de la última ventana cerrada
    Timer {
        id: orphan; interval: 5000
        onTriggered: Quickshell.execDetached(["sh", "-c", "pgrep -x wineserver >/dev/null || exit 0; pgrep -fi '\\.exe( |$)' >/dev/null || pkill -x wineserver"])
    }
    Timer { id: look; onTriggered: check.running = true }
    Process {
        id: check
        command: ["anura-fondo", "juegos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const playing = text.trim() !== ""
                if (!playing) {
                    root._seen = false
                    if (root._auto) { root._auto = false; SystemStatus.setGameMode(false) }
                } else if (!root._seen) {
                    root._seen = true
                    if (SystemStatus.gameMode) return
                    root._auto = true; SystemStatus.setGameMode(true)
                    Notifs.toast("Modo Juego", Prefs.gameFreeze ? "Efectos y apps de fondo en pausa mientras juegas" : "Animaciones y desenfoque en pausa mientras juegas", "input-gaming-symbolic")
                }
            }
        }
    }

    // ── Lo de fondo: congelar y repartir núcleos ──
    readonly property bool _wanted: SystemStatus.gameMode && (Prefs.gameFreeze || (Prefs.gameFocus && coresUseful))
    // con un panel abierto (lanzador, vista de ventanas…) todo despierta: desde ahí se cierran o se eligen apps
    readonly property bool _panel: Overlays.active !== ""
    on_WantedChanged: _wanted ? settle.restart() : _run(["soltar"])
    on_PanelChanged: if (_wanted && !settle.running) _run(_panel ? ["pausa"] : _apply())
    Connections {
        target: Prefs
        function onGameFreezeChanged() { root.background() }
        function onGameFocusChanged() { root.background() }
    }
    function background() { if (_wanted && !_panel && !settle.running) _run(_apply()) }
    function _apply() { return ["aplicar"].concat(Prefs.gameFreeze ? ["congelar"] : [], Prefs.gameFocus && coresUseful ? ["nucleos"] : []) }
    // el juego arranca primero: lo demás se congela unos segundos después
    Timer { id: settle; interval: 6000; onTriggered: root.background() }
    property var _next: null
    function _run(args) {
        if (act.running) { _next = args; return }     // solo importa la última orden
        act.command = ["anura-fondo"].concat(args); act.running = true
    }
    Process {
        id: act
        onExited: if (root._next) { const n = root._next; root._next = null; root._run(n) }
    }
    Process {
        running: true
        command: ["anura-fondo", "nucleos"]
        stdout: StdioCollector { onStreamFinished: root.coresUseful = text.trim() !== "" }
    }
    // si el shell se reinició a mitad de un juego, nada queda congelado
    Component.onCompleted: _run(["soltar"])
}
