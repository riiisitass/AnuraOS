pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// El oído y la voz de Ribbit (scripts/desktop/anura-voz): graba solo mientras el micrófono está encendido en pantalla,
// transcribe en este equipo con whisper.cpp y no guarda el audio. Nada de esto ocupa memoria si no se usa.
Singleton {
    id: root
    property bool canHear: false          // motor y modelo instalados
    property bool canSpeak: false
    property string model: ""             // "base" | "precisa"
    property bool known: false            // ya se miró qué hay instalado
    property bool listening: false
    property bool transcribing: false
    readonly property bool active: listening || transcribing
    readonly property bool preparing: StoreTask.busyId === "voz" || StoreTask.isQueued("voz")
    readonly property bool speaking: sayer.running
    property var levels: []               // lo último que se oyó, de 0 a 1, para la onda
    property string error: ""
    signal heard(string text)

    function check() { if (!look.running) look.running = true }
    Process {
        id: look
        command: ["anura-voz", "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const l of text.split("\n")) { const f = l.split("\t"); if (f[0] === "oir") root.canHear = f[1] === "1"; else if (f[0] === "hablar") root.canSpeak = f[1] === "1"; else if (f[0] === "modelo") root.model = f[1] || "" }
                root.known = true
                if (root._then) { const t = root._then; root._then = null; t() }
            }
        }
    }
    property var _then: null

    // un toque enciende el micrófono, otro termina y transcribe
    function toggle() {
        if (transcribing) return
        if (listening) { ear.write("fin\n"); return }
        error = ""
        if (!known) { _then = () => root.toggle(); check(); return }
        if (!canHear) { root.needed(); return }
        hush(); levels = []; listening = true; ear.running = true
    }
    function cancel() { if (ear.running) { ear.write("cancelar\n"); listening = false; transcribing = false; bail.restart() } }
    Timer { id: bail; interval: 1200; onTriggered: if (!root.active) ear.running = false }
    signal needed()                       // falta instalar: Ribbit lo cuenta y ofrece hacerlo

    Process {
        id: ear
        command: ["anura-voz", "escuchar"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: l => {
                const f = l.split("\t")
                if (f[0] === "nivel") root.levels = root.levels.concat([+f[1]]).slice(-40)
                else if (f[0] === "transcribiendo") { root.listening = false; root.transcribing = true }
                else if (f[0] === "texto") { root.listening = false; root.transcribing = false; if (f[1]) root.heard(f[1]); else root.error = "No alcancé a oírte" }
                else if (f[0] === "error") { root.error = f[1] === "falta" ? "Falta instalar la voz" : f[1]; if (f[1] === "falta") { root.canHear = false; root.needed() } }
            }
        }
        onExited: { root.listening = false; root.transcribing = false }
    }
    onErrorChanged: if (error) forget.restart()
    Timer { id: forget; interval: 5000; onTriggered: root.error = "" }

    function prepare(which) {
        StoreTask.start("voz", "La instalación", "El oído de Ribbit", ["anura-voz", "preparar", which || "base"],
            { ok: ["Ribbit ya puede oírte", "Toca el micrófono y habla"], started: which === "precisa" ? "Descargando unos 190 MB" : "Descargando unos 60 MB", done: () => root.check() })
    }
    function prepareSpeech() {
        StoreTask.start("voz-hablar", "La instalación", "La voz de Ribbit", ["anura-voz", "preparar-hablar"],
            { ok: ["Ribbit ya puede hablar", "Te leerá las respuestas cuando le preguntes hablando"], done: ok => { root.check(); if (ok) Prefs.set("ribbitSpeak", true) } })
    }

    // leer una respuesta en voz alta
    property string _text: ""
    function say(t) { hush(); _text = t; sayer.running = true }
    function hush() { sayer.running = false }
    Process {
        id: sayer
        command: ["anura-voz", "decir"]
        stdinEnabled: true
        onStarted: { write(root._text); stdinEnabled = false }
        onExited: stdinEnabled = true
    }
    Component.onCompleted: check()
}
