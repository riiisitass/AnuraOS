pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// «Desde Windows»: habla con anura-traer (carpetas personales y favoritos, Windows en solo lectura). Vive aquí
// y no en la página porque Personalizar se descarga de la memoria al cerrarla y cortaría la copia a la mitad.
// Sin buscar ni copiar no hay ningún proceso.
Singleton {
    id: root
    property string phase: "idle"     // idle · scanning · ready · copying · done
    property bool present: false      // hay un disco de Windows conectado
    property bool locked: false       // …pero cifrado con BitLocker
    property bool probed: false
    property var users: []            // [{ n, carpetas: [{ k, t, n, b, nube }], navegadores: [{ k, t, n }] }]
    property int user: 0
    property var picked: ({})         // clave → marcada
    property real free: 0
    property string status: ""        // qué está midiendo o copiando
    property string notice: ""        // aviso en la página (no cabe, cierra LibreWolf…)
    property real done: 0
    property real total: 0
    property bool marks: false        // va en los favoritos
    property var result: null
    property bool watched: false      // la página está a la vista: no hace falta avisar aparte
    readonly property bool busy: phase === "copying"
    onBusyChanged: SystemStatus.importing = busy
    readonly property var current: users[user] || null
    readonly property real size: current ? current.carpetas.reduce((a, c) => a + (picked[c.k] ? c.b : 0), 0) : 0
    readonly property bool any: !!current && (current.carpetas.some(c => picked[c.k]) || current.navegadores.some(c => picked[c.k]))

    function probe() { if (phase === "idle") look.running = true }
    function scan() { if (proc.running) return; users = []; notice = ""; result = null; status = ""; phase = "scanning"; proc.running = true }
    function choose(i) {
        const u = users[i], p = {}
        if (!u) return
        user = i
        // Descargas queda sin marcar: suele ser lo más pesado y lo que menos hace falta
        for (const c of u.carpetas) p[c.k] = c.k !== "descargas" && c.n > 0
        for (const c of u.navegadores) p[c.k] = true
        picked = p
    }
    function toggle(k) { const p = Object.assign({}, picked); p[k] = !p[k]; picked = p }
    function copy() {
        if (phase !== "ready" || !any) return
        notice = ""; done = 0; total = size; marks = false; status = ""; phase = "copying"
        send({ c: "copiar", u: user, carpetas: current.carpetas.filter(c => picked[c.k]).map(c => c.k), navegadores: current.navegadores.filter(c => picked[c.k]).map(c => c.k) })
    }
    function again() { result = null; if (proc.running) phase = "ready"; else scan() }
    function cancel() { if (busy) send({ c: "cancelar" }); else close() }
    // cierra anura-traer (y con él se desmonta Windows); mientras copia, sigue
    function close() { if (busy) return; proc.running = false; phase = "idle"; users = []; result = null; notice = "" }
    function send(o) { proc.write(JSON.stringify(o) + "\n") }
    function human(b) {
        const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0
        while (b >= 1000 && i < 4) { b /= 1000; i++ }
        return b.toLocaleString(Qt.locale("es_ES"), "f", i > 1 && b < 100 ? 1 : 0) + " " + u[i]
    }
    function count(n, one, many) { return n.toLocaleString(Qt.locale("es_ES"), "f", 0) + " " + (n === 1 ? one : many) }

    function got(m) {
        if (m.e === "midiendo") status = m.t
        else if (m.e === "listo") { free = m.libre; locked = m.bitlocker > 0; users = m.usuarios; choose(0); phase = "ready" }
        else if (m.e === "avance") { done = m.b; status = m.f; marks = !!m.fav }
        else if (m.e === "aviso") { notice = m.t; phase = "ready" }
        else if (m.e === "error") { notice = m.t; phase = busy ? "ready" : "idle" }
        else if (m.e === "fin") {
            result = m; phase = "done"
            // nadie mira: se suelta Windows ya y queda el resultado para cuando vuelvan a la página
            if (!watched) proc.running = false
            if (!watched) Notifs.toast(m.cancelado ? "Copia detenida" : "Copia de Windows lista", summary(m), "folder-download-symbolic")
        }
    }
    function summary(m) {
        const l = [count(m.copiados, "archivo copiado", "archivos copiados")]
        if (m.ya) l.push(count(m.ya, "ya estaba", "ya estaban"))
        if (m.fav && m.fav.nuevos) l.push(count(m.fav.nuevos, "favorito", "favoritos"))
        return l.join(" · ")
    }

    Process {
        id: look
        command: ["lsblk", "-rno", "FSTYPE"]
        stdout: StdioCollector { onStreamFinished: { root.present = /ntfs|bitlocker/i.test(text); root.locked = /bitlocker/i.test(text) && !/ntfs/i.test(text); root.probed = true } }
    }
    Process {
        id: proc
        command: ["anura-traer"]
        stdinEnabled: true
        stdout: SplitParser { onRead: l => { try { root.got(JSON.parse(l)) } catch (e) { console.warn("anura-traer:", l) } } }
        onExited: {
            if (root.phase === "scanning" || root.phase === "copying") { root.notice = root.notice || "La lectura de Windows se cortó. Vuelve a intentarlo."; root.phase = "idle" }
            else if (root.phase === "ready") root.phase = "idle"
        }
    }
}
