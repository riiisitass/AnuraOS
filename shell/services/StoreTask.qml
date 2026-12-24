pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lo que la Tienda está instalando, quitando o actualizando. Corre sin terminal (scripts/desktop/anura-progreso,
// que lee el porcentaje de pacman y flatpak) y vive aquí, no en Store.qml: esa ventana se descarga de la memoria al
// cerrarla, y así la tarea sigue y al volver a abrir la Tienda se ve por dónde va.
Singleton {
    id: root
    property string busyId: ""        // id de la app · "*" todo el sistema
    property string busyVerb: ""      // "La instalación" · "La desinstalación" · "La actualización"
    property string name: ""
    property string phase: ""         // «Descargando…»
    property real progress: 0         // 0..1
    property bool cancelable: false
    readonly property bool active: busyId !== ""
    signal finished()
    property var _end: []

    // una a la vez; false si ya hay otra en marcha
    function start(id, verb, name, command) {
        if (busyId !== "") {
            Notifs.toast("Anura Store", "Espera a que termine " + busyVerb.charAt(0).toLowerCase() + busyVerb.slice(1) + " de " + root.name, "dialog-information-symbolic")
            return false
        }
        busyVerb = verb; root.name = name; phase = "Preparando"; progress = 0; cancelable = true; _end = []
        busyId = id
        proc.command = ["anura-progreso"].concat(command)
        proc.running = true
        return true
    }
    function cancel() { if (proc.running && cancelable) proc.write("cancelar\n") }

    Process {
        id: proc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: l => {
                const f = l.split("\t")
                if (f[0] === "pct") root.progress = parseInt(f[1]) / 100
                else if (f[0] === "paso") root.phase = f[1].replace(/ [\w.+-]+$/, "")   // sin el id del paquete
                else if (f[0] === "cancelable") root.cancelable = f[1] === "1"
                else if (f[0] === "fin") root._end = f.slice(1)
            }
        }
        onExited: {
            const r = root._end[0] || "err", n = root.name, id = root.busyId
            const done = ({ "La instalación": "instalada", "La desinstalación": "desinstalada" })[root.busyVerb] || "actualizada"
            root.busyId = ""
            if (r === "ok") Notifs.toast(id === "*" ? "Sistema actualizado" : n + " " + done, id === "*" ? "Todo quedó al día" : done === "instalada" ? "Lista para usar" : "", "emblem-ok-symbolic")
            else if (r === "err") Notifs.toast("No se pudo completar: " + n, root._end[1] || "", "dialog-warning-symbolic",
                { actions: [{ t: "Ver detalles", a: () => Quickshell.execDetached(["sh", "-c", 'xdg-open "${XDG_CACHE_HOME:-$HOME/.cache}/anura/tienda.log"']) }] })
            root.finished()
        }
    }
}
