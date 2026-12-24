pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Actualizaciones pendientes: una sola búsqueda para la Tienda y para Personalizar › Acerca de.
Singleton {
    id: root
    property var list: []
    property bool failed: false
    property bool checked: false         // ya se buscó alguna vez en esta sesión
    property bool justDone: false        // se acaba de actualizar todo
    readonly property bool checking: proc.running
    readonly property bool updating: StoreTask.busyId === "*"
    // idle · searching · found · none · error · downloading · installing · done (components/UpdateOrb.qml las dibuja)
    readonly property string state: updating ? (/^Instal/.test(StoreTask.phase) ? "installing" : "downloading")
        : justDone ? "done" : checking ? "searching" : failed ? "error" : !checked ? "idle" : list.length ? "found" : "none"

    function check(byUser) { if (byUser) justDone = false; if (!proc.running) proc.running = true }
    // todo el sistema de una vez, por el camino de siempre: instantánea antes, módulo NVIDIA comprobado y Flatpak
    // al final. Un paquete suelto no se actualiza solo: dejaba el sistema a medias
    function updateAll() {
        justDone = false
        StoreTask.start("*", "La actualización", "todo el sistema", ["pkexec", "/usr/bin/ribbit", "update", "--progreso"],
                        { done: ok => { if (ok) { root.list = []; root.justDone = true; rest.restart() } } })
    }
    Timer { id: rest; interval: 20000; onTriggered: root.justDone = false }

    Process {
        id: proc
        // checkupdates: 0 = hay, 2 = al día, otro = no pudo mirar (sin internet): eso no es «Todo está al día»
        command: ["sh", "-c", "l=$(checkupdates 2>/dev/null); r=$?; printf '%s\\n' \"$l\" | awk 'NF {print \"R\\t\"$1\"\\t\"$2\" → \"$4}'; flatpak remote-ls --updates --columns=name,application,version 2>/dev/null | sed 's/^/F\\t/'; [ $r = 0 ] || [ $r = 2 ]"]
        onExited: code => { root.failed = code !== 0; root.checked = true }
        stdout: StdioCollector {
            onStreamFinished: root.list = text.split("\n").filter(l => l).map(l => {
                const p = l.split("\t")
                return p[0] === "F" ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: p[2], update: true } : { n: p[1], id: p[1], d: p[2], src: "repo", icon: p[1], update: true }
            })
        }
    }
}
