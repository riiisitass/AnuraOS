pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// El celular sin instalar nada (companion.py): página por QR para mandar fotos, archivos y texto, y manejar
// música y volumen. El servidor solo existe entre «Conectar el celular» y el cierre; sigue con la tarjeta cerrada
// únicamente si ya hay un celular aprobado (la píldora de la barra lo recuerda).
Singleton {
    id: root
    property string url: ""
    property string error: ""
    property var waiting: []            // [{ n, num, dev }] celulares que piden permiso
    property bool connected: false
    property string device: ""
    property int files: 0
    property var recent: []             // rutas de lo último que llegó, lo más nuevo primero
    property var texts: []              // últimos textos recibidos, solo en memoria
    readonly property bool running: server.running
    readonly property string qrFile: Quickshell.env("XDG_RUNTIME_DIR") + "/anura-celular-qr.png"
    signal qrReady()

    function start() {
        if (server.running) return
        url = ""; error = ""; waiting = []; connected = false; device = ""; files = 0; recent = []; texts = []
        server.running = true
    }
    function stop() { if (server.running) { server.quiet = true; server.signal(15) } }
    function allow(p) { device = p.dev; waiting = []; server.write("permitir " + p.n + "\n"); push.restart() }
    function deny(p) { waiting = waiting.filter(x => x.n !== p.n); server.write("rechazar " + p.n + "\n") }

    Process {
        id: server
        property bool quiet: false
        stdinEnabled: true
        command: ["python3", Quickshell.shellDir + "/services/companion.py"]
        stdout: SplitParser { onRead: l => root._line(l) }
        onExited: {
            const was = root.connected, q = quiet
            quiet = false; root.connected = false; root.waiting = []; root.url = ""
            Quickshell.execDetached(["rm", "-f", root.qrFile])
            if (!q && !root.error) root.error = "Conexión finalizada"
            if (was && !q) Notifs.toast("Celular desconectado", root.error, "phone-symbolic")
        }
    }
    Process {
        id: qr
        command: ["qrencode", "-t", "PNG", "-s", "8", "-m", "2", "-o", root.qrFile, root.url]
        onExited: code => { if (code === 0) root.qrReady(); else root.error = "Se requiere qrencode para mostrar el código" }
    }
    function _line(l) {
        const i = l.indexOf(" "), k = i < 0 ? l : l.slice(0, i), v = i < 0 ? "" : l.slice(i + 1)
        if (k === "url") { url = v; qr.running = true }
        else if (k === "error" || k === "fin") error = v
        else if (k === "pide") {
            const p = v.split(" ")
            waiting = waiting.concat([{ n: p[0], num: p[1], dev: p.slice(2).join(" ") }]).slice(-3)
            Notifs.cue("message")
        } else if (k === "conectado") { connected = true; push.restart() }
        else if (k === "archivo") { files++; recent = [v].concat(recent).slice(0, 4); got.list.push(v); got.restart() }
        else if (k === "texto") {
            let t = ""
            try { t = JSON.parse(v) } catch (e) { return }
            texts = [t].concat(texts).slice(0, 3)
            const actions = [{ t: "Copiar", a: () => root.copy(t) }]
            if (isLink(t)) actions.push({ t: "Abrir", a: () => root.openLink(t) })
            Notifs.toast("Texto recibido del celular", t.trim().slice(0, 160), "phone-symbolic", { actions: actions })
        } else if (k === "orden") {
            if (v === "toggle") Media.toggle()
            else if (v === "next") Media.next()
            else if (v === "prev") Media.previous()
            else if (v.startsWith("vol ")) SystemStatus.setVolume(parseFloat(v.slice(4)) || 0)
        }
    }
    function isLink(t) { return /^https?:\/\/[^\s"'<>]+$/i.test(t.trim()) }
    function copy(t) { Quickshell.execDetached(["wl-copy", "--", t]) }
    function openLink(t) { if (isLink(t)) Quickshell.execDetached(["xdg-open", t.trim()]) }

    // un solo aviso aunque lleguen veinte fotos
    Timer {
        id: got
        property var list: []
        interval: 1500
        onTriggered: {
            const l = list
            list = []
            if (!l.length) return
            const pic = l.length === 1 && /\.(jpe?g|png|webp|gif|bmp|avif)$/i.test(l[0])
            Notifs.toast(l.length === 1 ? "Archivo recibido del celular" : l.length + " archivos del celular", l.length === 1 ? l[0].split("/").pop() : "Guardados en Descargas › Del celular", "phone-symbolic",
                         { image: pic ? l[0] : "", tap: l.length === 1 ? () => Overlays.quickLook(l[0]) : null, actions: [{ t: "Mostrar", a: () => Paths.reveal(l[0]) }] })
        }
    }

    // lo que suena y el volumen: se manda solo cuando cambia y con un celular conectado
    readonly property string state: connected ? JSON.stringify({ titulo: Media.active ? Media.title : "", artista: Media.active ? Media.artist : "", suena: Media.playing, hay: Media.active,
                                                                 vol: SystemStatus.muted ? 0 : Math.round(SystemStatus.volume * 100) / 100 }) : ""
    onStateChanged: if (state) push.restart()
    Timer { id: push; interval: 120; onTriggered: if (root.connected && root.state) server.write("estado " + root.state + "\n") }
}
