pragma Singleton
import QtQuick
import Quickshell
import "../theme"
import "."

// Ribbit AI: conversación con el Ollama local (http://127.0.0.1:11434/api/chat).
// Si Ollama no responde, contesta con un aviso local y el flujo sigue funcionando.
Singleton {
    id: root

    readonly property string endpoint: Quickshell.env("RIBBIT_OLLAMA") || "http://127.0.0.1:11434"
    property string model: ""            // se elige en checkModel(): el primer qwen, si no el primero
    property bool online: false
    property bool busy: false
    property bool typing: false          // la caja de texto tiene contenido
    property string draft: ""            // texto a llevar a la cápsula (desde el lanzador)
    property bool error: false
    property bool happy: false           // acaba de responder: el orbe se alegra un momento
    property bool streaming: false       // ya llegan palabras de la respuesta
    property bool unread: false          // respondió con el panel cerrado (punto en el dock)
    property bool panelOpen: false
    onPanelOpenChanged: if (panelOpen) { unread = false; checkModel() }
    property var sent: []                // lo que escribió el usuario, para ↑ en la caja
    signal nudge()                       // cada tecla: el orbe asiente
    signal replied()

    // "quieto" | "escuchando" | "pensando" | "feliz" | "alerta"
    readonly property string orbState: busy ? (streaming ? "escuchando" : "pensando") : error ? "alerta" : happy ? "feliz" : typing ? "escuchando" : "quieto"
    readonly property string busyLabel: streaming ? "Ribbit · Escribiendo…" : "Ribbit · Pensando…"
    readonly property string statusLabel: online ? "Local · Ollama" : "Sin conexión"
    readonly property string modelLabel: model ? model.replace(/:latest$/, "") : "Qwen 2.5"

    // role: "user" | "assistant" ; text
    property ListModel messages: ListModel {}

    readonly property string systemPrompt:
        "Eres Ribbit, el asistente de RanitaxOS (Arch Linux con Hyprland). Responde en español, breve y claro. " +
        "Cuando sugieras comandos, ponlos en un bloque ```bash``` para que el usuario pueda ejecutarlos."

    function checkModel() {
        const x = new XMLHttpRequest()
        x.open("GET", endpoint + "/api/tags")
        x.timeout = 2500
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            if (x.status === 200) {
                try {
                    const names = (JSON.parse(x.responseText).models || []).map(m => m.name)
                    model = names.find(n => /qwen/i.test(n)) || names[0] || ""
                    online = model !== ""
                } catch (e) { online = false }
            } else online = false
        }
        x.send()
    }

    property var _xhr: null
    property int _slot: -1               // fila de la respuesta que se está escribiendo

    // Acciones que Ribbit hace por su cuenta, sin Ollama: responde al instante.
    // Devuelve el texto de la respuesta, o "" si no es una acción conocida.
    function localAction(t) {
        const q = t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[¿?¡!.]/g, "").trim()
        let m
        if ((m = q.match(/^(?:abre|abrir|abreme|inicia|iniciar|lanza|ejecuta|open)\s+(?:el |la |los |las )?(.+)$/))) {
            const want = m[1].trim()
            const apps = DesktopEntries.applications.values.filter(a => !a.noDisplay)
            const norm = x => (x || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            const hit = apps.find(a => norm(a.name) === want) || apps.find(a => norm(a.name).startsWith(want))
                     || apps.find(a => norm(a.name).includes(want) || norm(a.genericName).includes(want) || norm(a.id).includes(want))
            if (!hit) return "No encontré una app llamada «" + m[1] + "». Puedes buscarla en la Ranitax Store."
            hit.execute()
            return "Listo, abrí " + hit.name + "."
        }
        if (/modo (oscuro|noche)/.test(q)) { Theme.isDark = true; return "Listo, pasé al modo oscuro." }
        if (/modo (claro|dia)/.test(q)) { Theme.isDark = false; return "Listo, pasé al modo claro." }
        if (/(captura|pantallazo|screenshot)/.test(q)) { captureLater.restart(); return "Abro la captura: elige la región y pulsa Copiar o Guardar." }
        if ((m = q.match(/volumen (?:al |a |en )?(\d{1,3})/))) { SystemStatus.setVolume(Math.min(100, +m[1]) / 100); return "Volumen al " + Math.min(100, +m[1]) + " %." }
        if (/(sube|subir|mas) (el )?volumen/.test(q)) { SystemStatus.setVolume(Math.min(1, SystemStatus.volume + 0.1)); return "Subí el volumen al " + Math.round(SystemStatus.volume * 100) + " %." }
        if (/(baja|bajar|menos) (el )?volumen/.test(q)) { SystemStatus.setVolume(Math.max(0, SystemStatus.volume - 0.1)); return "Bajé el volumen al " + Math.round(SystemStatus.volume * 100) + " %." }
        if (/^(silencia|silenciar|mute)|quita(r)? el sonido/.test(q)) { if (!SystemStatus.muted) SystemStatus.toggleMute(); return "Silencié el sonido." }
        if (/no molestar/.test(q)) { const on = !/(desactiva|quita|apaga)/.test(q); Notifs.doNotDisturb = on; return on ? "Activé No molestar: las notificaciones esperan en silencio." : "Desactivé No molestar." }
        if (/luz nocturna/.test(q)) { const on = !/(desactiva|quita|apaga)/.test(q); SystemStatus.setNightLight(on); return on ? "Encendí la luz nocturna." : "Apagué la luz nocturna." }
        if (/(cambia|cambiar|pon|elegir) (el )?fondo|fondo de pantalla/.test(q)) { Overlays.open("wallpapers"); return "Te abro los fondos de pantalla." }
        if (/^(bloquea|bloquear) (la )?(pantalla|sesion|pc|equipo)?/.test(q)) { Quickshell.execDetached(["loginctl", "lock-session"]); return "Bloqueando la sesión." }
        if (/(personalizar|ajustes|configuracion)/.test(q) && q.split(" ").length <= 3) { Overlays.app("personalizar", ""); return "Te abro Personalizar." }
        return ""
    }
    Timer { id: captureLater; interval: 400; onTriggered: Overlays.capture() }

    // Respuesta en vivo: Ollama manda una línea JSON por trozo y la burbuja crece mientras llega.
    function send(text) {
        text = (text || "").trim()
        if (!text || busy) return
        error = false; happy = false
        sent = sent.concat([text]).slice(-30)
        messages.append({ role: "user", text: text })
        const local = localAction(text)
        if (local) {
            messages.append({ role: "assistant", text: local })
            happy = true; happyReset.restart()
            if (!panelOpen) unread = true
            return
        }
        busy = true; streaming = false

        const history = [{ role: "system", content: systemPrompt }]
        for (let i = 0; i < messages.count; i++)
            history.push({ role: messages.get(i).role, content: messages.get(i).text })

        const x = new XMLHttpRequest()
        _xhr = x
        let seen = 0, acc = ""
        const take = () => {
            const raw = x.responseText || ""
            const lines = raw.slice(seen).split("\n")
            const rest = lines.pop()                       // la última puede venir a medias
            seen = raw.length - rest.length
            for (const l of lines) {
                if (!l.trim()) continue
                try { const j = JSON.parse(l); if (j.message && j.message.content) acc += j.message.content } catch (e) {}
            }
            if (!acc) return
            if (_slot < 0) { messages.append({ role: "assistant", text: acc }); _slot = messages.count - 1 }
            else messages.setProperty(_slot, "text", acc)
            streaming = true
        }
        x.open("POST", endpoint + "/api/chat")
        x.timeout = 180000
        x.setRequestHeader("Content-Type", "application/json")
        x.onreadystatechange = () => {
            if (x !== _xhr) return
            if (x.readyState === 3) { take(); return }
            if (x.readyState !== XMLHttpRequest.DONE) return
            if (x.status === 200) take()
            if (acc) {
                online = true
                happy = true; happyReset.restart()
                if (!panelOpen) unread = true
                replied()
            } else if (!_stopped) {
                online = false
                error = true
                messages.append({ role: "assistant", text: offlineReply(text) })
                errorReset.restart()
            }
            _slot = -1; _xhr = null; _stopped = false
            busy = false; streaming = false
        }
        if (!model) model = "qwen2.5"
        _slot = -1
        x.send(JSON.stringify({ model: model, messages: history, stream: true }))
    }
    property bool _stopped: false
    // Detener: corta la respuesta y deja lo que alcanzó a escribir
    function stop() {
        if (!_xhr) return
        _stopped = true
        const x = _xhr
        if (_slot < 0) messages.append({ role: "assistant", text: "(Detenido antes de responder)" })
        x.abort()
        _slot = -1; _xhr = null; _stopped = false
        busy = false; streaming = false
    }

    function offlineReply(text) {
        return "No encuentro a Ollama en " + endpoint + ", así que por ahora respondo en modo local.\n\n" +
               "Para encenderlo y descargar el modelo:\n" +
               "```bash\nsudo systemctl enable --now ollama\nollama pull qwen2.5\n```\n" +
               "Cuando esté listo, vuelve a preguntarme: «" + text + "»."
    }

    function clear() { stop(); messages.clear(); error = false; happy = false }
    // vuelve a preguntar lo último (por si falló o se detuvo)
    function retry() {
        if (busy || !sent.length) return
        const t = sent[sent.length - 1]
        while (messages.count && messages.get(messages.count - 1).role === "assistant") messages.remove(messages.count - 1)
        if (messages.count && messages.get(messages.count - 1).role === "user") messages.remove(messages.count - 1)
        sent = sent.slice(0, -1)
        send(t)
    }

    // Divide un texto en trozos de prosa y bloques ```código```
    function segments(text) {
        const out = []
        const re = /```[a-zA-Z0-9_-]*\n?([\s\S]*?)```/g
        let last = 0, m
        while ((m = re.exec(text)) !== null) {
            if (m.index > last) out.push({ code: false, text: text.slice(last, m.index).trim() })
            out.push({ code: true, text: m[1].replace(/\n$/, "") })
            last = re.lastIndex
        }
        if (last < text.length) out.push({ code: false, text: text.slice(last).trim() })
        return out.filter(s => s.text.length > 0)
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", text])
        Notifs.toast("Copiado al portapapeles", text.split("\n")[0], "edit-copy-symbolic")
    }
    function runInKitty(code) {
        Quickshell.execDetached(["kitty", "--class", "ranitax-tarea", "--title", "Ribbit", "--hold", "sh", "-c", code])
    }

    Timer { id: errorReset; interval: 2400; onTriggered: root.error = false }
    Timer { id: happyReset; interval: 2600; onTriggered: root.happy = false }
    Component.onCompleted: checkModel()
}
