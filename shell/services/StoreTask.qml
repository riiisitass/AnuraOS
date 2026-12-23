pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lo que la Tienda está instalando, quitando o actualizando, en su terminal. Vive aquí y no en Store.qml porque
// esa ventana se descarga de la memoria al cerrarla y se llevaba la terminal: pacman quedaba cortado a la mitad.
Singleton {
    id: root
    property string busyId: ""        // id de la app · "*" todo el sistema · "catalogo"
    property string busyVerb: ""
    signal finished()
    // una a la vez; false si ya hay otra en marcha
    function start(id, verb, command) {
        if (busyId !== "") {
            Notifs.toast("Anura Store", "Espera a que termine " + busyVerb.charAt(0).toLowerCase() + busyVerb.slice(1) + " en curso", "dialog-information-symbolic")
            return false
        }
        busyId = id; busyVerb = verb
        proc.command = command
        proc.running = true
        return true
    }
    Process {
        id: proc
        onExited: { root.busyId = ""; root.finished() }
    }
}
