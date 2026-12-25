pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."

// El archivo que Ribbit tiene entre manos: se suelta en su panel, en el dock o en su widget. scripts/desktop/anura-leer
// saca el texto en este equipo y queda solo en la memoria hasta quitarlo. Ribbit.qml arma con él las preguntas al modelo.
Singleton {
    id: root
    property var file: null               // { nombre, tipo, texto, detalle, cortado, imagen }
    property string name: ""              // el que se está leyendo
    property bool offered: false          // hay un archivo en el aire, encima de Ribbit
    // no es proc.running: al llegar el texto el programa todavía no termina, y lo que se pide junto con el archivo
    // («Resume este archivo») se iba a la conversación normal, que contestaba sobre el archivo anterior
    property bool reading: false
    readonly property bool ready: file !== null && !reading
    readonly property bool long: file !== null && file.texto.length > part
    readonly property int part: 7500      // letras que entran cómodas en una pregunta (contexto de 4096)
    property string _task: ""             // pregunta que llegó junto con el archivo

    signal failed(string why)
    signal opened(string task)

    // lo que se pregunta mientras todavía se lee
    function ask(q) { _task = q }
    // ruta o file://… ; task: lo que hay que hacer apenas se lea («» = esperar a que el usuario pida algo)
    function open(p, task) {
        p = String(p || "").trim()
        if (/^file:\/\//.test(p)) { try { p = decodeURIComponent(p.replace(/^file:\/\/[^\/]*/, "")) } catch (e) { p = p.replace(/^file:\/\/[^\/]*/, "") } }
        if (!p.startsWith("/")) { failed("Solo puedo leer archivos que estén en este equipo."); return }
        run(p.replace(/\/+$/, "").split("/").pop(), ["anura-leer", p], task)
    }
    // lista de un «soltar»: se lee el primero
    function drop(urls, task) {
        if (!urls || !urls.length) return
        open(urls[0], task)
        if (urls.length > 1) Notifs.toast("Leo uno a la vez", "Empecé por " + name, "dialog-information-symbolic")
    }
    // lo que se ve en el monitor en uso; el panel se cierra antes para no salir en la foto
    function screen(task) {
        shot.output = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""; shot.task = task || ""
        Overlays.close(); shot.restart()
    }
    Timer {
        id: shot; interval: 450
        property string output: ""
        property string task: ""
        onTriggered: root.run("Tu pantalla", ["sh", "-c", 'rm -f "$XDG_RUNTIME_DIR"/ribbit-vista-*; f=$(mktemp -p "$XDG_RUNTIME_DIR" ribbit-vista-XXXXXX.png) || exit 1; trap \'rm -f "$f"\' EXIT; grim ${1:+-o "$1"} "$f" && anura-leer "$f"', "sh", output], task)
    }
    function run(n, cmd, task) {
        file = null; name = n; _task = task || ""; reading = true
        if (proc.running) { _next = cmd; proc.running = false }       // el nuevo parte cuando el anterior termina de cerrarse
        else { proc.command = cmd; proc.running = true }
    }
    property var _next: null
    function clear() { _next = null; proc.running = false; reading = false; file = null; name = ""; _task = "" }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim() || root._next) return                      // se cambió por otro archivo o se quitó
                let r = null
                root.reading = false
                try { r = JSON.parse(text) } catch (e) { r = { error: "No pude leerlo" } }
                if (r.error) { root.file = null; root.name = ""; root.failed(r.error); return }
                if (root.name === "Tu pantalla") r.nombre = root.name
                root.file = r
                root.opened(root._task); root._task = ""
            }
        }
        onExited: code => {
            if (root._next) { const c = root._next; root._next = null; Qt.callLater(() => { proc.command = c; proc.running = true }); return }
            if (code !== 0 && root.reading && !running) { root.reading = false; root.name = ""; root.failed("No pude leerlo") }
        }
    }

    // ── El texto, a la medida del modelo ──
    // todo el archivo en trozos parejos cortados en un punto natural; si es larguísimo, una muestra repartida
    readonly property int maxParts: 8
    function parts() {
        const t = file.texto, out = []
        for (let i = 0; i < t.length;) {
            let end = Math.min(t.length, i + part)
            if (end < t.length) { const cut = Math.max(t.lastIndexOf("\n", end), t.lastIndexOf(". ", end)); if (cut > i + part * 0.6) end = cut + 1 }
            out.push(t.slice(i, end)); i = end
        }
        if (out.length <= maxParts) return out
        const some = []
        for (let k = 0; k < maxParts; k++) some.push(out[Math.round(k * (out.length - 1) / (maxParts - 1))])
        return some
    }
    readonly property bool sampled: file !== null && (file.cortado || file.texto.length > part * maxParts)
    // para una pregunta: los párrafos que comparten palabras con ella, en su orden, y siempre el comienzo
    function about(q) {
        const t = file.texto
        if (t.length <= part) return t
        const norm = s => s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
        const words = norm(q).split(/[^a-z0-9ñ]+/).filter(w => w.length > 3)
        const bits = []
        for (let i = 0; i < t.length; i += 900) bits.push(t.slice(i, i + 1000))
        const score = bits.map((b, i) => { const n = norm(b); return { i: i, s: (i === 0 ? 1.5 : 0) + words.reduce((a, w) => a + Math.min(3, n.split(w.slice(0, 7)).length - 1), 0) } })
        const take = score.sort((a, b) => b.s - a.s || a.i - b.i).slice(0, Math.floor(part / 1000)).sort((a, b) => a.i - b.i)
        return take.map(x => bits[x.i]).join("\n[…]\n")
    }
}
