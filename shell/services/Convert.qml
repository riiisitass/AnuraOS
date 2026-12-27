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
    property int count: 0             // cuántos van, de total
    property int total: 0
    function start(what, files) {
        if (busy) { Notifs.toast("Hay una conversión en curso", "Espera a que finalice", "document-save-as-symbolic"); return }
        if (!files.length) return
        proc.done = []; proc.why = ""; proc.removed = ""; proc.was = 0; proc.now = 0; total = files.length; count = 0
        proc.weigh = what[0] === "foto" || what[0] === "audio" || what[0] === "video" && what[1] !== "mp3"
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
        property real was: 0         // peso de los originales y de las copias
        property real now: 0
        property bool weigh: false
        property bool stopped: false
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("avance ")) root.progress = parseInt(l.slice(7)) || 0
                else if (l.startsWith("ok ")) { proc.done.push(l.slice(3)); root.count++ }
                else if (l.startsWith("peso ")) { const p = l.split(" "); proc.was += +p[1]; proc.now += +p[2] }
                else if (l.startsWith("error ")) { proc.why = l.slice(6); root.count++ }
                else if (l.startsWith("quitado ")) proc.removed = l.slice(8)
            }
        }
        onExited: {
            const ok = done, one = ok.length === 1, clean = root.cleaning
            root.busy = false
            if (stopped) { stopped = false; return }
            const name = one ? ok[0].split("/").pop() : ok.length + " archivos"
            if (!ok.length) { Notifs.toast(clean ? "No se pudo crear la copia" : "No se pudo convertir", why || "No se pudo completar", "dialog-warning-symbolic"); return }
            const actions = (one ? [{ t: "Enviar al celular", a: () => Overlays.share(ok[0]) }] : [])
                .concat([{ t: "Mostrar", a: () => Paths.reveal(ok[0]) }])
            const miss = ok.length < root.total ? " · " + (root.total - ok.length) + " no se pudo: " + why : ""
            if (clean) Notifs.toast(one ? "Copia sin metadatos creada" : "Copias sin metadatos creadas", (removed ? "Se quitó: " + removed : "No contenía datos personales") + miss, "security-high-symbolic", { actions: actions })
            else {
                // «2,4 MB → 380 KB (84 % menos)»; sacar el sonido de un video no se compara
                const less = was > 0 ? Math.round((1 - now / was) * 100) : 0
                const size = weigh && now > 0 ? "\n" + Paths.weight(was) + " → " + Paths.weight(now) + (less > 0 ? " (" + less + " % menos)" : "") : ""
                Notifs.toast("Listo", name + size + miss, "document-save-as-symbolic",
                             { actions: actions, image: one && /\.(jpe?g|png|webp)$/i.test(ok[0]) ? ok[0] : "", tap: one ? () => Overlays.quickLook(ok[0]) : null })
            }
        }
    }
}
