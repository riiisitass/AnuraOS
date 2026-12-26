pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."
import "RibbitActions.js" as Actions

// Las conversaciones con Ribbit, guardadas solo en este equipo (~/.local/state/anura/ribbit, que solo puede leer su
// dueño). Se conservan las últimas 30; se apaga o se borra todo en Personalizar › Ribbit.
Singleton {
    id: root
    readonly property int keep: 30
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/ribbit"
    property var list: []                 // [{ id, title, at, items: [{ role, text, at, file, tone }] }], la más nueva primero
    property real current: 0              // la que está en pantalla; 0 si todavía no se guarda
    property bool loaded: false

    function snapshot() {
        const l = []
        for (let i = 0; i < Ribbit.messages.count; i++) { const m = Ribbit.messages.get(i); l.push({ role: m.role, text: m.text.slice(0, 20000), at: m.at || "", file: m.file || "", tone: m.tone || "", action: Actions.known(m.action).join("|") }) }
        return l.slice(-80)
    }
    function save() {
        if (!Prefs.ribbitHistory || !loaded) return
        const items = snapshot(), ask = items.find(m => m.role === "user")
        if (!ask || items.length < 2) return
        if (!current) current = Date.now()
        const id = current
        list = [{ id: id, title: ask.text.replace(/\s+/g, " ").slice(0, 80), at: Date.now(), items: items }].concat(list.filter(c => c.id !== id)).slice(0, keep)
        later.restart()
    }
    function open(id) {
        const c = list.find(x => x.id === id)
        if (!c || Ribbit.busy) return
        Ribbit.clear(); Ribbit._last = ""      // «Otra respuesta» repetía la pregunta de la conversación anterior
        for (const m of c.items) Ribbit.push({ role: m.role, text: m.text, at: m.at, file: m.file || "", tone: m.tone || "", action: Actions.known(m.action).join("|"), prompt: "" })
        current = id
    }
    function remove(id) { list = list.filter(c => c.id !== id); if (current === id) current = 0; later.restart() }
    function wipe() { list = []; current = 0; later.stop(); Quickshell.execDetached(["rm", "-f", dir + "/charlas.json"]) }
    function when(t) {
        const d = new Date(t), day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime(), days = Math.round((day(new Date()) - day(d)) / 86400000)
        return days <= 0 ? Qt.formatTime(d, "HH:mm") : days === 1 ? "Ayer" : Qt.locale("es_ES").toString(d, days < 300 ? "d MMM" : "d MMM yyyy")
    }

    Timer { id: later; interval: 800; onTriggered: { if (saver.running) { restart(); return } saver.running = true } }
    // por un temporal con permisos 600: nadie más lo lee, y un corte a la mitad no deja el archivo roto (tiene que terminar en «]»)
    Process {
        id: saver
        stdinEnabled: true
        command: ["sh", "-c", 'umask 077; mkdir -p "$1" && chmod 700 "$1" && cat > "$1/.nuevo" && [ "$(tail -c 1 "$1/.nuevo")" = "]" ] && mv -f "$1/.nuevo" "$1/charlas.json"', "sh", root.dir]
        onStarted: { write(JSON.stringify(root.list)); stdinEnabled = false }
        onExited: stdinEnabled = true
    }
    FileView {
        path: root.dir + "/charlas.json"
        printErrors: false
        onLoadFailed: root.loaded = true
        onLoaded: {
            if (root.loaded) return
            try { root.list = JSON.parse(text()).filter(c => c.id && c.items) }
            catch (e) { Quickshell.execDetached(["cp", path, path + ".roto"]) }      // se aparta antes de escribir encima
            root.loaded = true
        }
    }
    onLoadedChanged: if (loaded && !Ribbit.busy) save()      // lo primero que se dijo, si llegó antes de leer el archivo
    Connections { target: Ribbit; function onSettled() { root.save() } }
}
