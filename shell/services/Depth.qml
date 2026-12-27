pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Efecto profundidad: la hora queda detrás del personaje del fondo (bloqueo y reloj «Grande» del escritorio).
// anura-depth-mask recorta al personaje una sola vez por fondo y lo guarda en ~/.cache/anura/depth; aquí solo
// se lee el resultado. Con paisajes, videos o sin el programa, `ready` es false y el reloj queda normal.
// Quien dibuja usa components/DepthCut.qml.
Singleton {
    id: root

    readonly property bool wanted: Prefs.clockDepth && VideoWall.video === ""
    // fondos de lago incluidos: en el bloqueo la hora asoma detrás de las montañas (scripts/crestas.py). El número
    // es la altura de las cumbres al centro, de 0 a 1 en la foto, para que tapen solo el pie de los números
    readonly property var ridges: ({ "lago-noche": 0.462, "lago-dia": 0.463, "horizonte-noche": 0.432, "horizonte-dia": 0.432 })
    readonly property string _wall: Wallpaper.baseName(Wallpaper.source)
    readonly property bool hasCrest: Prefs.clockDepth && _wall in ridges
    readonly property string crest: hasCrest ? Qt.resolvedUrl("../assets/crestas/" + _wall + ".webp") : ""
    readonly property real ridge: hasCrest ? ridges[_wall] : 0
    property bool busy: false
    property var info: null                  // JSON del programa
    property string dataFor: ""              // a qué fondo corresponde
    readonly property bool ready: wanted && !!info && info.compatible === true && dataFor === Wallpaper.source
    readonly property string cut: ready ? "file://" + info.recorte + "?" + info.usado : ""
    // para Personalizar: qué pasó con el fondo actual
    readonly property string status: !Prefs.clockDepth ? "La hora queda detrás del personaje de tu fondo"
        : hasCrest ? "La hora del bloqueo asoma detrás de las montañas"
        : VideoWall.video !== "" ? "No funciona con fondos en video"
        : busy ? "Recortando al personaje…"
        : failed ? "No se pudo analizar este fondo"
        : ready ? "Activo con este fondo" + (Prefs.depthAlways ? "" : ", mientras la hora se pueda leer")
        : info ? "Este fondo no tiene un personaje: la hora queda normal" : "La hora queda detrás del personaje de tu fondo"
    property bool failed: false

    // cuánto del rectángulo (en pantalla) tapa el personaje, de 0 a 1. El fondo se muestra recortado para
    // llenar la pantalla (PreserveAspectCrop) y en el bloqueo, además, con un leve acercamiento.
    function cover(x, y, w, h, sw, sh, zoom) {
        if (!ready || w <= 0 || h <= 0 || sw <= 0 || sh <= 0) return 0
        const d = root.info, k = Math.max(sw / d.ancho, sh / d.alto) * zoom
        const col = v => ((v - sw / 2) / k + d.ancho / 2) / d.ancho * d.columnas
        const row = v => ((v - sh / 2) / k + d.alto / 2) / d.alto * d.filas
        let sum = 0
        const n = 40, m = 12
        for (let j = 0; j < m; j++) {
            const r = Math.max(0, Math.min(d.filas - 1, Math.floor(row(y + (j + 0.5) * h / m))))
            for (let i = 0; i < n; i++) {
                const c = Math.max(0, Math.min(d.columnas - 1, Math.floor(col(x + (i + 0.5) * w / n))))
                sum += d.grilla.charCodeAt(r * d.columnas + c) - 48
            }
        }
        return sum / (n * m * 9)
    }
    // con más de 55 % tapado la hora no se lee; con casi nada no hay efecto que mostrar
    function fits(x, y, w, h, sw, sh, zoom) { const c = cover(x, y, w, h, sw, sh, zoom); return c > 0.01 && (c <= 0.55 || Prefs.depthAlways) }

    // al cambiar de fondo (o encender el efecto) espera un momento: pasar rápido por varios no los recorta todos,
    // y mientras se juega no se toca el procesador
    readonly property string job: wanted && !SystemStatus.gameMode ? Wallpaper.source : ""
    onJobChanged: { proc.running = false; if (job !== "" && job !== dataFor) later.restart() }
    Timer { id: later; interval: 900; onTriggered: root.run() }
    function run() {
        if (job === "") return
        proc.running = false
        failed = false
        proc.target = job
        proc.command = ["anura-depth-mask", job]
        busy = true
        proc.running = true
    }
    Process {
        id: proc
        property string target: ""
        stdout: StdioCollector { id: out }
        onExited: code => {
            root.busy = false
            if (target !== root.job) return          // cambió de fondo a mitad de camino: ya viene otro
            let j = null
            try { if (code === 0) j = JSON.parse(out.text) } catch (e) { /* queda j nulo: failed */ }
            root.failed = !j
            root.info = j
            root.dataFor = j ? target : ""
        }
    }

    // ── Modelo opcional para anime (168 MB): Personalizar › Bloqueo › «Mejorar recorte» ──
    property bool hasBig: false
    property int progress: -1                // 0-100 mientras descarga
    readonly property bool downloading: big.running && progress >= 0
    function checkBig() { probe.running = true }
    Component.onCompleted: { checkBig(); if (job !== "") later.restart() }
    Process {
        id: probe
        command: ["anura-depth-modelo", "estado"]
        stdout: StdioCollector { onStreamFinished: root.hasBig = text.trim() === "si" }
    }
    function improve() { if (big.running) return; progress = 0; big.command = ["anura-depth-modelo", "instalar"]; big.running = true }
    function cancel() { big.running = false }
    function removeBig() { if (big.running) return; progress = -1; big.command = ["anura-depth-modelo", "quitar"]; big.running = true }
    Process {
        id: big
        property bool stopped: false
        onRunningChanged: if (running) stopped = false
        stdout: SplitParser { onRead: l => { const n = parseInt(l); if (!isNaN(n)) root.progress = n } }
        stderr: StdioCollector { id: bigErr }
        onExited: (code, how) => {
            const was = root.progress
            root.progress = -1
            root.checkBig()
            if (was >= 0 && code === 0) { Notifs.toast("Recorte mejorado", "Los personajes de anime se recortan con más detalle", "emblem-ok-symbolic"); root.run() }
            else if (was >= 0 && how === 0 && bigErr.text.trim() !== "") Notifs.toast("No se pudo mejorar el recorte", bigErr.text.trim() + ". Puedes intentarlo de nuevo: sigue donde quedó.", "dialog-warning-symbolic")
            else if (was < 0) root.run()
        }
    }
}
