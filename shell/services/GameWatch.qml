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
    readonly property double since: _since
    property double _since: 0         // cuándo empezó la partida y cómo se llama su ventana (resumen al cerrar)
    property string _game: ""
    property bool coresUseful: false  // procesador híbrido o de dos bloques: vale la pena repartir núcleos

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            // al cerrar una ventana: si ya no queda ningún programa de Windows abierto, cierra el
            // wineserver que quedó huérfano (si no, el juego a veces no vuelve a abrir)
            if (ev.name === "closewindow")
                orphan.restart()
            if ((Prefs.autoGameMode || Prefs.gameSummary) && ["openwindow", "closewindow", "fullscreen"].includes(ev.name)) {
                // al cerrar se espera más: muchos juegos cierran su lanzador antes de abrir la ventana buena
                look.interval = ev.name === "closewindow" ? 3000 : 600
                look.restart()
                if (ev.name === "openwindow") late.restart()
            }
            if (SystemStatus.gameMode && ev.name === "activewindowv2") root.background()
        }
    }
    // un juego puede cargar su motor o cambiar de nombre después de abrir la ventana: se mira otra vez
    Timer { id: late; interval: 9000; onTriggered: look.restart() }
    // una sola vez, 5 s después de la última ventana cerrada
    Timer {
        id: orphan; interval: 5000
        onTriggered: Quickshell.execDetached(["sh", "-c", "pgrep -x wineserver >/dev/null || exit 0; pgrep -fi '\\.exe( |$)' >/dev/null || pkill -x wineserver"])
    }
    // si la consulta anterior sigue en marcha, se repite al terminar: perderla dejaba el Modo Juego puesto o sin poner
    property bool _again: false
    Timer { id: look; onTriggered: if (check.running) root._again = true; else check.running = true }
    Process {
        id: check
        command: ["anura-fondo", "juegos"]
        onExited: if (root._again) { root._again = false; look.restart() }
        stdout: StdioCollector {
            onStreamFinished: {
                const playing = text.trim() !== ""
                root._track(playing, text.trim().split("\n")[0])
                if (!Prefs.autoGameMode) { root._seen = false; return }
                if (!playing) {
                    root._seen = false
                    if (root._auto) { root._auto = false; SystemStatus.setGameMode(false) }
                } else if (!root._seen) {
                    root._seen = true
                    if (SystemStatus.gameMode) return
                    root._auto = true; SystemStatus.setGameMode(true)
                    Notifs.toast("Modo Juego", Prefs.gameFreeze ? "Efectos y apps en segundo plano en pausa" : "Animaciones y blur en pausa", "input-gaming-symbolic")
                }
            }
        }
    }

    // ── Resumen de partida ──
    function _track(playing, address) {
        if (playing) {
            const w = Hyprland.toplevels.values.find(t => ("0x" + t.address).endsWith(address.replace(/^0x/, "")))
            const n = (w?.title || w?.wayland?.appId || "").trim()
            if (!_since) { _since = Date.now(); _game = n }
            else if (n && !_game) _game = n
            if (Prefs.gameSummary) { Quickshell.execDetached(["anura-partida", "grabar"]); record.tries = 0; record.restart() }
            return
        }
        record.stop()
        const from = _since
        _since = 0
        if (!from || !Prefs.gameSummary || Date.now() - from < 120000) return      // menos de 2 minutos no es una partida
        summary.command = ["anura-partida", "resumen", String(Math.floor(from / 1000)), _game || "Tu juego"]
        summary.running = true
    }
    // Proton puede tardar varios segundos en empezar a dibujar, y antes de eso no hay a quién pedirle el registro:
    // se insiste a los 7, 20 y 45 s (pedirlo dos veces no hace nada)
    Timer {
        id: record
        property int tries: 0
        interval: [7000, 13000, 25000][tries] ?? 25000
        onTriggered: { Quickshell.execDetached(["anura-partida", "grabar"]); if (++tries < 3) restart() }
    }
    function played(min) { return min < 60 ? min + " min" : Math.floor(min / 60) + " h" + (min % 60 ? " " + (min % 60) + " min" : "") }
    function details(r) {
        return [r.fps + " FPS" + (r.antes && Math.abs(r.fps - r.antes) >= 3 ? " (" + (r.fps > r.antes ? "+" : "−") + Math.abs(r.fps - r.antes) + " que la sesión anterior)" : ""),
                "en lo más pesado " + r.bajos,
                r.tirones === 0 ? "sin tirones" : r.tirones === 1 ? "1 tirón" : r.tirones + " tirones",
                r.gpu ? "gráfica hasta " + r.gpu + "°" : "", r.cpu ? "procesador hasta " + r.cpu + "°" : ""].filter(x => x).join(" · ")
    }
    signal summaryReady()
    Process {
        id: summary
        stdout: StdioCollector {
            onStreamFinished: {
                let r = null
                try { r = JSON.parse(text) } catch (e) { return }
                Notifs.toast(r.nombre + " · " + root.played(r.minutos),
                             r.fps ? root.details(r) : "Datos de FPS no disponibles. El juego no permite medirlos o debes volver a iniciar sesión", "input-gaming-symbolic",
                             { tap: () => Overlays.app("personalizar", "juegos"), actions: r.fps ? [{ t: "Ver partidas", a: () => Overlays.app("personalizar", "juegos") }] : [] })
                root.summaryReady()
            }
        }
    }
    // MangoHud se carga al entrar a la sesión (MANGOHUD=1); sus registros se prenden en su archivo de ajustes
    function setSummary(on) {
        Prefs.set("gameSummary", on)
        measure.command = ["sh", "-c", 'd="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"; mkdir -p "$d"; if [ "$1" = si ]; then printf "MANGOHUD=1\n" > "$d/90-anura-resumen.conf"; else rm -f "$d/90-anura-resumen.conf"; fi; exec anura-partida medir "$1"', "medir", on ? "si" : "no"]
        measure.running = true
    }
    Process {
        id: measure
        stdout: StdioCollector {
            onStreamFinished: {
                const own = text.trim() === "propio"
                if (own && Prefs.gameSummary) Notifs.toast("Resumen de partida", "Tienes tu propio MangoHud.conf: agrega ahí output_folder con la ruta completa de ~/.cache/anura/partidas, log_interval=0 y control=anura-mangohud-%p", "input-gaming-symbolic")
                else Notifs.toast("Resumen de partida", Prefs.gameSummary ? (Quickshell.env("MANGOHUD") === "1" ? "La medición comenzará con el próximo juego" : "La medición comenzará al volver a iniciar sesión") : "Desactivado", "input-gaming-symbolic")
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
