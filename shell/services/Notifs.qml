pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "."

// Servidor de notificaciones del escritorio (org.freedesktop.Notifications).
// Guarda las recibidas para el centro de notificaciones.
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

    // Toasts: el de una notificación nueva o uno interno del shell (Notifs.toast(...))
    signal toastRequested(var t)     // { summary, body, icon, photo, appName }
    property bool doNotDisturb: Prefs.doNotDisturb
    // No molestar por un rato: se apaga solo a esa hora (0 = sin límite)
    // se recuerda: si el equipo se reiniciaba antes de esa hora, quedaba puesto para siempre
    property double dndUntil: Prefs.dndUntil
    onDndUntilChanged: if (Prefs.dndUntil !== dndUntil) Prefs.set("dndUntil", dndUntil)
    function dndFor(minutes) { doNotDisturb = true; dndUntil = Date.now() + minutes * 60000; dndTimer.restart() }
    // hasta las 8 de la mañana que viene
    function dndTomorrow() { const n = new Date(), m = new Date(n); m.setHours(8, 0, 0, 0); if (m <= n) m.setDate(m.getDate() + 1); dndFor((m - n) / 60000) }
    Timer {
        id: dndTimer
        interval: 15000; repeat: true; running: root.dndUntil > 0
        onTriggered: if (Date.now() >= root.dndUntil) { root.doNotDisturb = false; root.toast("No molestar desactivado", "Las notificaciones volverán a mostrarse", "notifications-symbolic") }
    }
    onDoNotDisturbChanged: {
        if (!doNotDisturb) dndUntil = 0
        if (Prefs.doNotDisturb !== doNotDisturb) Prefs.set("doNotDisturb", doNotDisturb)   // se recuerda al reiniciar
    }
    // extra (opcional): { image: ruta de una vista previa, actions: [{ t, a }], tap: función al hacer clic, urgent: sale aunque esté «No molestar», stay: se queda hasta cerrarlo }
    function toast(summary, body, icon, extra) {
        const x = extra || {}
        toastRequested({ summary: summary, body: body || "", icon: icon || "", photo: "", appName: "AnuraOS",
                         image: x.image || "", actions: x.actions || [], tap: x.tap || null, urgent: !!x.urgent, stay: !!x.stay, own: true })
    }

    function dismiss(n) { n.dismiss() }
    function isUrgent(n) { return !!n && n.urgency === NotificationUrgency.Critical }
    // ── Sonidos (Personalizar › Sonidos) ── cada tema trae los seis: aviso, captura, conectado, papelera, listo y tiempo
    // «ninguno» los calla todos; en Modo Juego no suena nada del sistema (las muestras de Personalizar sí)
    function play(event, theme, loud) {
        const v = Math.pow(Math.max(0, Math.min(1, Prefs.soundVolume)), 1.6) * (loud || 1)      // el oído no es lineal
        Quickshell.execDetached(["sh", "-c", 'f="$1/$2/$3.wav"; [ -f "$f" ] || f="$1/$2/aviso.wav"; [ -f "$f" ] || f=/usr/share/sounds/freedesktop/stereo/message.oga; '
                                 + 'timeout 5 pw-play --volume "$4" "$f" >/dev/null 2>&1 || timeout 5 paplay --volume "$5" "$f"',
                                 "sonido", Quickshell.shellDir + "/../assets/sonidos", theme, event, v.toFixed(3), String(Math.round(v * 65536))])
    }
    function soundOn(event) { return !Prefs.mutedSounds.includes(event) && (Prefs.systemSounds || event === "aviso" || event === "tiempo") }
    // chime(tema): muestra de ese tema; chime(): el aviso de siempre. alarm: terminó un temporizador
    function chime(theme) {
        const t = theme || Prefs.sound
        if (!t || t === "ninguno" || !theme && (SystemStatus.gameMode || !soundOn("aviso"))) return
        play("aviso", t)
    }
    function alarm() { if (Prefs.sound !== "ninguno" && soundOn("tiempo")) play("tiempo", Prefs.sound) }
    // toque breve de una acción, más bajo que un aviso. Los nombres son los de freedesktop
    readonly property var _cues: ({ "camera-shutter": "captura", "device-added": "conectado", "trash-empty": "papelera", "complete": "listo", "message": "aviso" })
    function cue(name) {
        const e = _cues[name]
        if (!e || Prefs.sound === "ninguno" || SystemStatus.gameMode || !soundOn(e)) return
        play(e, Prefs.sound, 0.6)
    }
    // hace algo y avisa según cómo terminó de verdad: ok y bad son [título, texto, ícono]; ok puede ser null
    function run(cmd, ok, bad, done) { runner.createObject(root, { command: cmd, ok: ok, bad: bad, done: done || null }).running = true }
    Component {
        id: runner
        Process {
            property var ok: null
            property var bad: null
            property var done: null
            onExited: code => {
                const t = code === 0 ? ok : bad
                if (t) root.toast(t[0], t[1] || "", t[2] || "dialog-warning-symbolic")
                if (done) done(code === 0)
                destroy()
            }
        }
    }
    function emptyTrash() {
        run(["anura-papelera", "vaciar"], ["Papelera vacía", "Los elementos se eliminaron de forma permanente", "user-trash-symbolic"],
            ["No se pudo vaciar por completo", "Algunos archivos están en uso o no tienes permiso para eliminarlos"], ok => { if (ok) cue("trash-empty") })
    }
    // en silencio: de noche (si está activado) o mientras corre un enfoque del Pomodoro. Solo calla los
    // avisos de las apps (quedan en el centro de control); los del sistema y del propio Pomodoro sí salen
    readonly property bool quietNow: (Prefs.quietNights && inQuiet(Clock.now.getHours()))
                                     || (Focus.running && !Focus.onBreak)
    function inQuiet(h) { const a = Prefs.quietFrom, b = Prefs.quietTo; return a === b ? false : a < b ? h >= a && h < b : h >= a || h < b }
    function toggleMute(app) {
        Prefs.set("mutedApps", Prefs.mutedApps.indexOf(app) >= 0 ? Prefs.mutedApps.filter(a => a !== app) : Prefs.mutedApps.concat([app]))
    }
    property var times: ({})                 // id → cuándo llegó (para «hace 5 min»)
    function ago(n) {
        const t = times[n.id]; if (!t) return ""
        const m = Math.floor((Date.now() - t) / 60000)
        return m < 1 ? "ahora" : m < 60 ? "hace " + m + " min" : m < 1440 ? "hace " + Math.floor(m / 60) + " h" : m < 2880 ? "ayer" : "hace " + Math.floor(m / 1440) + " días"
    }
    function buttons(n) {
        const own = (n.actions || []).filter(a => a.identifier !== "default" && a.text).slice(0, 3)
            .map(a => ({ t: a.text, a: () => a.invoke() }))
        const c = code(n.summary + " " + n.body)
        // «Copiar código» primero: se copia y el aviso se va (ya cumplió)
        return c ? [{ t: "Copiar " + c, a: () => { Quickshell.execDetached(["wl-copy", "--", c]); n.dismiss() } }].concat(own.slice(0, 2)) : own
    }
    // Código de verificación (2FA, OTP, PIN) de 4 a 8 cifras, si el texto habla de uno.
    // «123 456» y «123-456» se copian juntos.
    function code(text) {
        const t = (text || "").replace(/<[^>]*>/g, " ")
        if (!/(c[oó]digo|code|verificaci|verify|otp|2fa|\bpin\b|token|clave|contrase)/i.test(t)) return ""
        const m = t.match(/(?:^|[^\d])(\d{3}[ -]\d{3}|\d{4,8})(?![\d])/)
        return m ? m[1].replace(/[ -]/g, "") : ""
    }
    // muchas apps avisan sin mandar su ícono: se toma el de la app instalada con ese nombre
    function iconOf(n) {
        if (n.appIcon) return n.appIcon
        if (n.desktopEntry) { const d = DesktopEntries.byId(n.desktopEntry); if (d?.icon) return d.icon }
        return !n.appName || ["notify-send", "AnuraOS"].includes(n.appName) ? "" : DesktopEntries.heuristicLookup(n.appName)?.icon || ""
    }
    function defaultAction(n) {
        const d = (n.actions || []).find(a => a.identifier === "default")
        return d ? () => d.invoke() : null
    }
    function clearAll() {
        const all = list.slice()
        for (const n of all) n.dismiss()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            n.tracked = true
            root.times[n.id] = Date.now()
            n.closed.connect(() => { delete root.times[n.id] })
            if (n.appName && n.appName !== "notify-send" && !Prefs.knownApps.includes(n.appName)) Prefs.set("knownApps", Prefs.knownApps.concat([n.appName]).slice(-40))
            // no molestar, horas de silencio o app silenciada: queda en el centro, sin aviso (las urgentes sí avisan)
            const urgent = n.urgency === NotificationUrgency.Critical
            if (urgent || (!root.doNotDisturb && !root.quietNow && !SystemStatus.gameMode && Prefs.mutedApps.indexOf(n.appName) < 0)) {
                // un recordatorio se queda hasta que se cierra: vence justo cuando nadie mira la pantalla
                const stay = urgent && n.appName === "Ribbit"
                root.chime("")
                root.toastRequested({ summary: n.summary, body: n.body, icon: root.iconOf(n), photo: n.image || "", appName: n.appName,
                                      // los botones de la notificación (p. ej. «Responder», «Abrir») también en el aviso
                                      actions: stay ? [{ t: "Listo", a: () => n.dismiss() }] : root.buttons(n), tap: root.defaultAction(n), urgent: urgent, stay: stay })
            }
        }
    }
}
