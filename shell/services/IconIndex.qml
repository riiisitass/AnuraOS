pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Índice de los íconos simbólicos de WhiteSur por variante, armado una vez al arrancar.
// Sirve para que en modo claro los glifos sean oscuros (WhiteSur-light / WhiteSur) y en modo
// oscuro, claros (WhiteSur-dark): Quickshell.iconPath solo conoce el tema del sistema.
Singleton {
    id: root
    property var light: ({})   // nombre → ruta con glifo oscuro
    property var dark: ({})    // nombre → ruta con glifo claro
    function path(name, lightGlyph) { return (lightGlyph ? dark : light)[name] ?? "" }

    // Íconos de apps Flatpak que el tema no encuentra: Qt fija las carpetas de íconos al arrancar, así que lo
    // instalado después (o la primera app Flatpak) salía con el ícono genérico. Se buscan al primer fallo.
    property var apps: ({})
    property var _missed: ({})
    function app(name) {
        const k = name.toLowerCase()
        if (apps[k]) return apps[k]
        if (!_missed[k]) { _missed[k] = true; Qt.callLater(() => appScan.running = true) }
        return ""
    }
    Process {
        id: appScan
        command: ["sh", "-c", 'find -L "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/share/icons" /var/lib/flatpak/exports/share/icons -path "*/apps/*" \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null']
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {}, r = {}
                text.split("\n").forEach(p => {
                    if (!p || p.endsWith("-symbolic.svg")) return
                    const k = p.slice(p.lastIndexOf("/") + 1, -4).toLowerCase()
                    const m = p.match(/\/(\d+)x\d+(@2)?\//), s = p.endsWith(".svg") ? 9999 : m ? +m[1] : 1
                    if (!(r[k] >= s)) { r[k] = s; o[k] = "file://" + p }
                })
                root.apps = o
            }
        }
    }

    Process {
        running: true
        command: ["sh", "-c", 'cd /usr/share/icons && find WhiteSur-dark WhiteSur-light WhiteSur -name "*-symbolic.svg" 2>/dev/null']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = {}, d = {}
                // prioridad: carpeta «symbolic» antes que las de tamaño; WhiteSur-light antes que WhiteSur
                const rank = p => (p.indexOf("/symbolic/") >= 0 ? 0 : 1) + (p.startsWith("WhiteSur/") ? 2 : 0)
                text.split("\n").forEach(p => {
                    if (!p) return
                    const n = p.slice(p.lastIndexOf("/") + 1, -4)
                    const full = "file:///usr/share/icons/" + p
                    if (p.startsWith("WhiteSur-dark/")) { if (!d[n] || p.indexOf("/symbolic/") >= 0) d[n] = full }
                    else if (!l[n] || rank(p) < l[n].r) l[n] = { f: full, r: rank(p) }
                })
                const lo = {}
                for (const k in l) lo[k] = l[k].f
                root.light = lo; root.dark = d
            }
        }
    }
}
