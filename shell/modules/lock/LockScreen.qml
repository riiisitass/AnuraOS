import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../../theme"
import "../../services"

// Bloqueo de verdad: protocolo ext-session-lock (Hyprland no muestra ni deja usar nada más) y la
// contraseña comprobada por PAM, con las mismas reglas que hyprlock (/etc/pam.d/hyprlock).
// Si el shell se cae con la pantalla bloqueada, Hyprland la mantiene bloqueada y anura-shell abre
// hyprlock para poder entrar: la marca $XDG_RUNTIME_DIR/anura-bloqueado le avisa.
Item {
    id: root
    signal covered()            // Hyprland ya bloqueó: lo que haya debajo no se ve
    signal opened()             // contraseña correcta y pantalla ya abierta
    signal unavailable()        // Hyprland no aceptó el bloqueo: que se encargue hyprlock
    // se lleva aquí y no con un enlace a lock.locked: Quickshell no avisa bien el cambio al abrir, el enlace
    // se quedaba en true y después del primer desbloqueo la pantalla ya no volvía a bloquearse
    property bool active: false
    readonly property string flag: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/anura-bloqueado"
    property bool _micWas: false

    function engage() {
        // una actualización cambia los archivos del shell y lo recarga: con la pantalla bloqueada eso la abriría
        StoreTask.locked = true
        gate.message = ""; gate.failed = false; gate.leaving = false
        Quickshell.execDetached(["touch", flag])
        // con la pantalla bloqueada nadie te escucha: el micrófono vuelve como estaba al entrar
        _micWas = SystemStatus.hasMic && !SystemStatus.micMuted
        if (_micWas) { SystemStatus.toggleMic(); Quickshell.execDetached(["touch", flag + "-mic"]) }
        gate.checkCaps()
        active = true
        lock.locked = true
        confirm.restart()
    }
    function _done() {
        active = false
        confirm.stop()
        Quickshell.execDetached(["rm", "-f", flag])
        // si el escritorio se reinició con la pantalla bloqueada, _micWas se perdió y el micrófono quedaba silenciado
        Quickshell.execDetached(["sh", "-c", '[ -e "$1" ] && rm -f "$1" && exec wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0', "sh", flag + "-mic"])
        StoreTask.locked = false
    }
    // Hyprland confirma el bloqueo (secure) apenas cubre todas las pantallas
    Timer { id: confirm; interval: 3000; onTriggered: if (!lock.locked) { root._done(); root.unavailable() } }
    readonly property bool secured: lock.secure
    onSecuredChanged: if (secured) root.covered()

    WlSessionLock {
        id: lock
        WlSessionLockSurface {
            color: Theme.bootBlack
            LockView { anchors.fill: parent; auth: gate; leaving: gate.leaving }
        }
    }

    QtObject {
        id: gate
        property string message: ""
        property bool failed: false
        property bool leaving: false
        property bool caps: false
        readonly property bool checking: pam.active || leaving
        property string _typed: ""
        signal rejected()
        signal accepted()
        function edited() { if (failed) { failed = false; message = "" } }
        function checkCaps() { capsLater.restart() }
        function submit(t) {
            if (!t || checking) return
            _typed = t; failed = false; message = "Comprobando…"
            if (!pam.start()) fail("No se pudo verificar la contraseña")
        }
        function fail(m) { _typed = ""; failed = true; message = m; rejected() }
    }
    // el estado de Bloq Mayús se consulta al bloquear y al tocar la tecla
    Timer { id: capsLater; interval: 80; onTriggered: capsProc.running = true }
    Process {
        id: capsProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { gate.caps = (JSON.parse(text).keyboards || []).some(k => k.main && k.capsLock) } catch (e) { /* sin el dato solo falta el aviso de Mayúsculas */ } } }
    }

    PamContext {
        id: pam
        config: "hyprlock"
        property string note: ""
        onActiveChanged: if (active) note = ""
        onPamMessage: {
            if (responseRequired) respond(gate._typed)
            // p. ej. «La cuenta está bloqueada (quedan 10 minutos)» tras varios intentos fallidos
            else if (messageIsError || /bloquead|locked|minut/i.test(message)) note = message
        }
        onCompleted: r => {
            if (r === PamResult.Success) { gate._typed = ""; gate.message = ""; gate.accepted(); gate.leaving = true; open.start() }
            else gate.fail(Overlays.authNote(note) || (r === PamResult.MaxTries ? "Demasiados intentos. Espera un momento" : "Contraseña incorrecta"))
        }
        onError: gate.fail("No se pudo verificar la contraseña")
    }
    // las tarjetas se desvanecen y recién ahí se abre, con la cortina ya debajo
    Timer { id: open; interval: 180; onTriggered: { lock.locked = false; root._done(); root.opened() } }
}
