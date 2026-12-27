pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Pomodoro compartido (widget de escritorio y panel de la Isla):
// 25 min de enfoque, 5 de descanso, 4 sesiones por ciclo.
Singleton {
    id: root
    property bool onBreak: false
    property int total: 25 * 60
    property int left: total
    property bool running: false
    property int session: 1
    readonly property string text: String(Math.floor(left / 60)).padStart(2, "0") + ":" + String(left % 60).padStart(2, "0")
    readonly property real progress: 1 - left / total

    property int focusMin: 25          // duración elegida en el widget Pomodoro
    property int breakMin: 5
    // la cuenta va contra la hora de término: restando de a uno se atrasaba con el equipo suspendido o cargado
    property real end: 0
    function setMode(brk) { running = false; onBreak = brk; total = (brk ? breakMin : focusMin) * 60; left = total; save() }
    function start() { end = Date.now() + left * 1000; running = true; save() }
    function save() { if (file.ready) file.setText(JSON.stringify({ onBreak: onBreak, total: total, left: left, end: end, running: running, session: session })) }
    // en pausa no se pierde lo avanzado: solo vuelve a empezar si cambió la duración de lo que está en curso
    function setDurations(f, b) { focusMin = f; breakMin = b; if (!running && total !== (onBreak ? b : f) * 60) setMode(onBreak) }
    function reset() { setMode(onBreak) }
    function toggle() { if (running) { running = false; save() } else start() }

    Timer {
        interval: 1000; repeat: true; running: root.running
        onTriggered: {
            root.left = Math.max(0, Math.ceil((root.end - Date.now()) / 1000))
            if (root.left > 0) return
            const wasBreak = root.onBreak
            if (wasBreak) root.session = root.session % 4 + 1
            root.setMode(!wasBreak)
            root.start()
            Notifs.toast(wasBreak ? "De vuelta al enfoque" : "¡Hora de un descanso!",
                         wasBreak ? "Sesión " + root.session + " de 4 · " + root.focusMin + (root.focusMin === 1 ? " minuto" : " minutos") : root.breakMin + (root.breakMin === 1 ? " minuto" : " minutos") + " de pausa", "alarm-symbolic")
        }
    }
    // sigue donde iba aunque el escritorio se reinicie; si venció hace más de una hora, empieza de nuevo
    FileView {
        id: file
        property bool ready: false
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/pomodoro.json"
        printErrors: false
        onLoadFailed: ready = true
        onLoaded: {
            if (ready) return
            try {
                const j = JSON.parse(text())
                if (j.total > 0 && j.left > 0 && !(j.running && j.end < Date.now() - 3600000)) {
                    root.onBreak = !!j.onBreak; root.total = j.total; root.left = Math.min(j.left, j.total)
                    root.session = Math.max(1, Math.min(4, j.session || 1)); root.end = j.end || 0; root.running = !!j.running
                }
            } catch (e) { /* dañado: se empieza de cero */ }
            ready = true
        }
    }
}
