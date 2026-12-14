pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Procesos de las apps: saber si una sigue corriendo sin ventanas (Steam en segundo plano,
// apps en la bandeja) y cerrarla del todo. «Salir» pide cerrar con calma (Steam con -shutdown,
// el resto con TERM) y, si a los 5 s sigue viva, la termina.
Singleton {
    id: root

    // ejecutable de una app del dock o del lanzador ("" si no se sabe)
    function binOf(app) {
        if (!app) return ""
        const c = (app.cmd && app.cmd.length) ? app.cmd : (app.entry && app.entry.command) ? app.entry.command : []
        if (!c.length) return ""
        // flatpak run org.x.Y  →  se busca por el id de la app
        if (c[0].endsWith("flatpak")) return c.find(a => /^[\w-]+\.[\w.-]+$/.test(a)) || ""
        if (c[0] === "sh" || c[0] === "env") return ""
        return c[0]
    }

    // pregunta si corre; cb(true/false)
    function check(app, cb) {
        const b = binOf(app)
        if (!b) { cb(false); return }
        const p = probe.createObject(root, { bin: b, cb: cb })
        p.running = true
    }
    Component {
        id: probe
        Process {
            property string bin
            property var cb
            command: ["sh", "-c", 'n=$(basename -- "$1"); pgrep -x -- "${n:0:15}" >/dev/null || pgrep -f -- "$1" >/dev/null', "p", bin]
            onExited: code => { cb(code === 0); destroy() }
        }
    }

    function quit(app) {
        const b = binOf(app)
        if (!b) return
        Quickshell.execDetached(["sh", "-c", `
b="$1"; n=$(basename -- "$b"); n=\${n:0:15}
alive() { pgrep -x -- "$n" >/dev/null || pgrep -f -- "$b" >/dev/null; }
if [ "$n" = steam ]; then steam -shutdown >/dev/null 2>&1 & else pkill -TERM -x -- "$n" || pkill -TERM -f -- "$b"; fi
for i in 1 2 3 4 5 6 7 8 9 10; do alive || exit 0; sleep 0.5; done
pkill -KILL -x -- "$n" || pkill -KILL -f -- "$b"`, "salir", b])
    }
}
