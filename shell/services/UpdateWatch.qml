pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Avisa de que hay actualizaciones sin que haya que abrir la Tienda: quien instala desde una ISO antigua se entera.
// Con mejoras de AnuraOS, una vez al día como máximo; si solo hay paquetes sueltos (casi siempre hay), una por semana.
Singleton {
    id: root
    readonly property string title: "Hay actualizaciones disponibles"
    // nunca sobre un juego, el bloqueo, No molestar o un panel abierto: espera a que se pueda
    readonly property bool calm: !SystemStatus.gameMode && !SystemStatus.covered && !VideoWall.locked && !Notifs.doNotDisturb
        && !Notifs.quietNow && Overlays.active === "" && !Updates.updating
    property double _next: Date.now() + 180000      // la primera búsqueda, a los 3 minutos de entrar
    property bool _mine: false                      // la búsqueda en curso la pidió este vigilante
    property bool _due: false                       // hay algo que avisar

    function ours() { return Updates.list.some(u => /^(anura|ribbit|calamares)/.test(u.id)) }
    function late() {
        const age = Date.now() - Prefs.updateNoticeAt
        return age < 0 || age >= (ours() ? 1 : 7) * 86400000       // age < 0: el reloj estaba adelantado
    }
    function look() {
        if (!calm) return
        if (_due) { say(); return }
        if (Date.now() < _next || !SystemStatus.online || SystemStatus.noInternet || SystemStatus.metered) return
        _next = Date.now() + 1800000                // si no se pudo mirar, otra vez en media hora
        gate.running = true
    }
    function say() {
        _due = false
        if (!Updates.list.length || !late()) return
        clear()
        const n = Updates.list.length
        notice.body = ours() ? "Incluyen mejoras de AnuraOS" : n === 1 ? "1 elemento pendiente" : n + " elementos pendientes"
        Prefs.set("updateNoticeAt", Date.now())
        notice.running = true
    }
    // quita del centro el aviso anterior: al salir uno nuevo y al terminar de actualizar
    function clear() { for (const n of Notifs.list.slice()) if (n.summary === title) n.dismiss() }

    Timer { interval: 60000; repeat: true; running: Prefs.updateNotices; onTriggered: root.look() }
    Connections {
        target: Updates
        function onSettled() {
            if (!root._mine) return
            root._mine = false
            if (Updates.failed) return
            root._next = Date.now() + 21600000
            root._due = Updates.list.length > 0 && root.late()
            root.look()
        }
        function onJustDoneChanged() { if (Updates.justDone) { root._due = false; root.clear() } }
    }
    // ni en la sesión en vivo ni antes de terminar la bienvenida
    Process {
        id: gate
        command: ["sh", "-c", '[ ! -d /run/archiso ] && [ -f "${XDG_STATE_HOME:-$HOME/.local/state}/anura/setup.json" ]']
        onExited: code => { if (code === 0) { root._mine = true; Updates.check() } }
    }
    // notify-send y no un aviso propio: así también queda en el centro de notificaciones
    Process {
        id: notice
        property string body: ""
        command: ["notify-send", "-a", "AnuraOS", "-i", "software-update-available-symbolic", "-A", "default=Abrir", "-A", "ya=Actualizar", "-A", "luego=Más tarde", root.title, body]
        stdout: SplitParser {
            onRead: l => {
                if (l === "ya" && !Updates.updating) Updates.updateAll()
                if (l === "ya" || l === "default") Overlays.app("store", "actualizaciones")
            }
        }
    }
}
