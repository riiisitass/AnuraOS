pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lo que Clips está recortando o convirtiendo (anura-clips). Vive aquí y no en la ventana porque esa se
// descarga de la memoria al cerrarla y cortaría la conversión.
Singleton {
    id: root
    property string busy: ""          // "" · recortar · discord
    property int progress: 0
    property bool watched: false      // la ventana está a la vista
    signal saved(string path)
    signal failed(string why)
    function start(verb, file, from, to) {
        if (busy) return
        progress = 0; proc.out = ""; proc.why = ""; busy = verb
        proc.command = ["anura-clips", verb, file, from.toFixed(3), to.toFixed(3)]
        proc.running = true
    }
    function cancel() { proc.stopped = true; proc.running = false }
    function reveal(f) { Quickshell.execDetached(["thunar", f.replace(/\/[^\/]*$/, "")]) }
    Process {
        id: proc
        property string out: ""
        property string why: ""
        property bool stopped: false
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("avance ")) root.progress = parseInt(l.slice(7)) || 0
                else if (l.startsWith("ok ")) proc.out = l.slice(3)
                else if (l.startsWith("error ")) proc.why = l.slice(6)
            }
        }
        onExited: {
            const f = out, verb = root.busy
            root.busy = ""
            if (stopped) { stopped = false; return }
            if (f) root.saved(f); else root.failed(why || "No se pudo guardar el video")
            if (root.watched) return
            if (f) Notifs.toast(verb === "discord" ? "Video listo para Discord" : "Recorte guardado", f.split("/").pop(), "media-record-symbolic",
                                { actions: [{ t: "Mostrar en la carpeta", a: () => root.reveal(f) }] })
            else Notifs.toast("No se guardó el video", why, "dialog-warning-symbolic")
        }
    }
}
