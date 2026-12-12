pragma Singleton
import QtQuick
import Quickshell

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

    // "quieto" | "escuchando" | "pensando" | "alerta"
    readonly property string orbState: busy ? "pensando" : error ? "alerta" : typing ? "escuchando" : "quieto"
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

    function send(text) {
        text = (text || "").trim()
        if (!text || busy) return
        error = false
        messages.append({ role: "user", text: text })
        busy = true

        const history = [{ role: "system", content: systemPrompt }]
        for (let i = 0; i < messages.count; i++)
            history.push({ role: messages.get(i).role, content: messages.get(i).text })

        const x = new XMLHttpRequest()
        x.open("POST", endpoint + "/api/chat")
        x.timeout = 120000
        x.setRequestHeader("Content-Type", "application/json")
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            let reply = ""
            if (x.status === 200) {
                try { reply = JSON.parse(x.responseText).message.content } catch (e) {}
            }
            if (reply) {
                online = true
                messages.append({ role: "assistant", text: reply })
            } else {
                online = false
                error = true
                messages.append({ role: "assistant", text: offlineReply(text) })
                errorReset.restart()
            }
            busy = false
        }
        if (!model) model = "qwen2.5"
        x.send(JSON.stringify({ model: model, messages: history, stream: false }))
    }

    function offlineReply(text) {
        return "No encuentro a Ollama en " + endpoint + ", así que por ahora respondo en modo local.\n\n" +
               "Para encenderlo y descargar el modelo:\n" +
               "```bash\nsudo systemctl enable --now ollama\nollama pull qwen2.5\n```\n" +
               "Cuando esté listo, vuelve a preguntarme: «" + text + "»."
    }

    function clear() { messages.clear(); error = false }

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
    Component.onCompleted: checkModel()
}
