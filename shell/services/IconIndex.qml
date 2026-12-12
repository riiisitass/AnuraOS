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
