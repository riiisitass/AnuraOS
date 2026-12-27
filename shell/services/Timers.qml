pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Temporizadores rápidos («timer 10m pasta» en el lanzador o a Ribbit): la cuenta se ve en la isla y al
// terminar avisa con «+5 min». Se guardan, así que siguen aunque el escritorio se reinicie.
Singleton {
    id: root
    property var list: []               // [{ id, label, end, total }], el que termina antes primero
    property real now: Date.now()
    readonly property var next: list.length ? list[0] : null
    readonly property int left: next ? Math.max(0, Math.ceil((next.end - now) / 1000)) : 0
    readonly property real progress: next ? Math.max(0, Math.min(1, 1 - (next.end - now) / next.total)) : 0
    readonly property string text: clock(left)

    function clock(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), p = n => String(n).padStart(2, "0")
        return h ? h + ":" + p(m) + ":" + p(s % 60) : p(m) + ":" + p(s % 60)
    }
    // «10 min», «1 h 30 min», «45 s»
    function human(ms) {
        const s = Math.round(ms / 1000), h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), r = s % 60
        return [h ? h + " h" : "", m ? m + " min" : "", r ? r + " s" : ""].filter(x => x).join(" ")
    }
    // dicho entero: «1 hora y 30 minutos», «1 minuto»
    function words(ms) {
        const s = Math.round(ms / 1000), n = (v, u) => v ? v + " " + u + (v === 1 ? "" : "s") : ""
        const l = [n(Math.floor(s / 3600), "hora"), n(Math.floor(s % 3600 / 60), "minuto"), n(s % 60, "segundo")].filter(x => x)
        return l.length > 1 ? l.slice(0, -1).join(", ") + " y " + l[l.length - 1] : l[0] || "0 segundos"
    }
    // «una hora y media», «media hora», «un cuarto de hora» o «5» a secas → con cifras, para parse()
    function digits(q) {
        return q.replace(/[!?.\s]+$/, "").replace(/,?\s*(por favor|gracias)$/i, "")
                .replace(/^(?:una?\s+)?hora y media(?![a-z])/i, "1 h 30 min").replace(/^media hora(?![a-z])/i, "30 min")
                .replace(/^(?:un\s+)?cuarto de hora(?![a-z])/i, "15 min").replace(/^(\d+)\s*h(?:oras?)? y media(?![a-z])/i, "$1 h 30 min")
                .replace(/^una?\s+(?=hora|minuto)/i, "1 ").replace(/^(\d+)(?=$|\s+(?:de|para)\s)/i, "$1 min")
    }
    function put(l) { list = l.sort((a, b) => a.end - b.end); file.setText(JSON.stringify(list)) }
    function add(ms, label) {
        now = Date.now()
        put(list.concat([{ id: now + "-" + list.length, label: label || "", end: now + ms, total: ms }]))
    }
    function cancel(id) { put(list.filter(t => t.id !== id)) }

    // «timer 10m pasta», «temporizador de 1h 30m», «15m horno», «45s» → { ms, label } o null
    function parse(q) {
        const m = q.trim().match(/^(?:(?:timer|temporizador|avísame en|avisame en)\s+(?:de\s+)?)?(\d{1,4}(?:[.,]\d+)?)\s*(horas?|hrs?|h|minutos?|mins?|m|segundos?|segs?|s)(?:\s*(?:y\s+)?(\d{1,2})\s*(?:minutos?|mins?|m)?(?=\s|$))?(?:\s+(?:de\s+|para\s+(?:el\s+|la\s+)?)?(\S.*))?$/i)
        if (!m) return null
        const u = m[2][0].toLowerCase(), n = parseFloat(m[1].replace(",", "."))
        if (m[3] && u !== "h") return null
        const ms = Math.round(n * (u === "h" ? 3600000 : u === "m" ? 60000 : 1000)) + (m[3] ? +m[3] * 60000 : 0)
        return ms >= 1000 && ms <= 86400000 ? { ms: ms, label: m[4] ? m[4].charAt(0).toUpperCase() + m[4].slice(1) : "" } : null
    }

    Timer {
        interval: 1000; repeat: true; running: root.list.length > 0; triggeredOnStart: true
        onTriggered: {
            root.now = Date.now()
            const due = root.list.filter(t => t.end <= root.now)
            if (!due.length) return
            root.put(root.list.filter(t => t.end > root.now))
            for (const t of due)
                Notifs.toast(t.label || "Terminó el tiempo", (t.label ? "Terminó el tiempo · " : "") + root.human(t.total), "alarm-symbolic",
                             { actions: [{ t: "+5 min", a: () => root.add(300000, t.label) }] })
            Notifs.alarm()
        }
    }
    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/temporizadores.json"
        printErrors: false
        onLoaded: {
            if (root.list.length) return
            // los que vencieron con el equipo apagado hace más de una hora ya no interesan
            try { root.list = JSON.parse(text()).filter(t => t.end > Date.now() - 3600000) } catch (e) { /* dañado: se empieza sin temporizadores */ }
        }
    }
}
