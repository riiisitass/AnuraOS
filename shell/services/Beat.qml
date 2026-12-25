pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "."

// El pulso de lo que suena, para que Ribbit baile a compás. Escucha solo el nivel de la salida de audio (un número,
// no el sonido) y solo mientras alguien baila en pantalla. Cada golpe se anota y cada segundo se busca el compás que
// mejor los explica (80 a 180 por minuto). Si la canción no marca ninguno, baila a 120.
Singleton {
    id: root
    property int dancers: 0                       // cuántos Ribbit bailan a la vista
    readonly property bool listening: dancers > 0 && Media.playing
    property real period: 0.5                     // segundos por golpe
    property real origin: 0                       // hora de un golpe
    property real trust: 0                        // 0 a 1: qué tan claro se oye el compás

    function now() { return Date.now() / 1000 }
    // golpes desde el origen: la parte entera cuenta, la decimal es dónde va dentro del compás
    function phase() { return (now() - origin) / period }

    property var _hits: []
    property real _slow: 0
    property real _fast: 0
    property real _last: 0
    onListeningChanged: { _hits = []; _slow = 0; _fast = 0; trust = 0; period = 0.5; origin = now() }

    PwObjectTracker { objects: root.listening && Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    PwNodePeakMonitor {
        id: mon
        node: root.listening ? Pipewire.defaultAudioSink : null
        enabled: root.listening
    }
    Timer {
        interval: 20; repeat: true; running: root.listening
        onTriggered: {
            const v = mon.peak || 0, t = root.now()
            root._fast += (v - root._fast) * 0.55
            root._slow += (v - root._slow) * 0.07
            if (root._fast > root._slow * 1.16 + 0.012 && t - root._last > 0.2) { root._last = t; root._hits = root._hits.concat([t]).slice(-28) }
        }
    }
    Timer {
        interval: 1000; repeat: true; running: root.listening
        onTriggered: {
            const h = root._hits.filter(t => t > root.now() - 12)
            if (h.length < 6) { root.trust *= 0.7; return }
            let best = 0, bp = root.period, ba = 0
            for (let p = 0.333; p <= 0.75; p += 0.004) {
                let x = 0, y = 0
                for (const t of h) { const a = 2 * Math.PI * ((t - h[0]) / p); x += Math.cos(a); y += Math.sin(a) }
                // el compás en marcha tiene ventaja: no salta entre dos parecidos
                const s = Math.hypot(x, y) / h.length * (Math.abs(p - root.period) < 0.012 ? 1.12 : 1)
                if (s > best) { best = s; bp = p; ba = Math.atan2(y, x) }
            }
            root.trust = Math.min(1, best)
            if (best < 0.55) return
            root.period = bp
            root.origin = h[0] + ba / (2 * Math.PI) * bp
        }
    }
}
