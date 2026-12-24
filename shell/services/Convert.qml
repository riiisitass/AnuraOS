pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Convertir, achicar o limpiar archivos (anura-convertir). Vive aquí para seguir aunque se cierre la tarjeta.
Singleton {
    id: root
    property bool busy: false
    onBusyChanged: SystemStatus.converting = busy
    property bool cleaning: false     // «Copia sin rastros»
    property int progress: 0
    function start(what, files) {
        if (busy) { Notifs.toast("Ya se está convirtiendo algo", "Espera a que termine", "document-save-as-symbolic"); return }
        if (!files.length) return
        proc.done = []; proc.why = ""; proc.removed = ""; proc.total = files.length
        progress = 0; busy = true; cleaning = what[0] === "rastros"
        proc.command = ["anura-convertir"].concat(what, files)
        proc.running = true
    }
    function cancel() { proc.stopped = true; proc.running = false }
    Process {
        id: proc
        property var done: []
        property string why: ""
        property string removed: ""
        property int total: 0
        property bool stopped: false
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("avance ")) root.progress = parseInt(l.slice(7)) || 0
                else if (l.startsWith("ok ")) proc.done.push(l.slice(3))
                else if (l.startsWith("error ")) proc.why = l.slice(6)
                else if (l.startsWith("quitado ")) proc.removed = l.slice(8)
            }
        }
        onExited: {
            const ok = done, one = ok.length === 1, clean = root.cleaning
            root.busy = false
            if (stopped) { stopped = false; return }
            const name = one ? ok[0].split("/").pop() : ok.length + " archivos"
            if (!ok.length) { Notifs.toast(clean ? "No se hizo la copia" : "No se pudo convertir", why || "Algo falló", "dialog-warning-symbolic"); return }
            const actions = (one ? [{ t: "Al celular", a: () => Overlays.share(ok[0]) }] : [])
                .concat([{ t: "Mostrar", a: () => Quickshell.execDetached(["thunar", ok[0].replace(/\/[^\/]*$/, "")]) }])
            const miss = ok.length < total ? " · " + (total - ok.length) + " no se pudo: " + why : ""
            if (clean) Notifs.toast(one ? "Copia sin rastros lista" : "Copias sin rastros listas", (removed ? "Se quitó: " + removed : "No traía datos tuyos") + miss, "security-high-symbolic", { actions: actions })
            else Notifs.toast("Listo", name + miss, "document-save-as-symbolic", { actions: actions })
        }
    }
}
