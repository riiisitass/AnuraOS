pragma Singleton
import QtQuick
import Quickshell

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
    function setMode(brk) { running = false; onBreak = brk; total = (brk ? breakMin : focusMin) * 60; left = total }
    // en pausa no se pierde lo avanzado: solo vuelve a empezar si cambió la duración de lo que está en curso
    function setDurations(f, b) { focusMin = f; breakMin = b; if (!running && total !== (onBreak ? b : f) * 60) setMode(onBreak) }
    function reset() { setMode(onBreak) }
    function toggle() { running = !running }

    Timer {
        interval: 1000; repeat: true; running: root.running
        onTriggered: {
            if (--root.left > 0) return
            const wasBreak = root.onBreak
            if (wasBreak) root.session = root.session % 4 + 1
            root.setMode(!wasBreak)
            root.running = true
            Notifs.toast(wasBreak ? "De vuelta al enfoque" : "¡Hora de un descanso!",
                         wasBreak ? "Sesión " + root.session + " de 4 · " + root.focusMin + (root.focusMin === 1 ? " minuto" : " minutos") : root.breakMin + (root.breakMin === 1 ? " minuto" : " minutos") + " de pausa", "alarm-symbolic")
        }
    }
}
