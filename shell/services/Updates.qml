pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Actualizaciones pendientes: una sola búsqueda para la Tienda y para Personalizar › Acerca de.
Singleton {
    id: root
    property var list: []
    property bool failed: false
    property bool checked: false         // ya se buscó alguna vez en esta sesión
    property bool justDone: false        // se acaba de actualizar todo
    // una revisión de fondo (al abrir la Tienda, al terminar de instalar algo) no interrumpe lo que se está viendo
    property bool loud: false
    readonly property bool checking: proc.running && (loud || !checked)
    readonly property bool updating: StoreTask.busyId === "*"
    // idle · searching · found · none · error · downloading · installing · done (components/UpdateStage.qml y UpdateSystem.qml los dibujan)
    readonly property string state: updating ? (/^Instal/.test(StoreTask.phase) ? "installing" : "downloading")
        : justDone ? "done" : checking ? "searching" : failed ? "error" : !checked ? "idle" : list.length ? "found" : "none"

    function check(byUser) { if (byUser) { justDone = false; loud = true } if (!proc.running) proc.running = true }
    // todo el sistema de una vez, por el camino de siempre: instantánea antes, módulo NVIDIA comprobado y Flatpak
    // al final. Un paquete suelto no se actualiza solo: dejaba el sistema a medias
    function updateAll() {
        justDone = false
        StoreTask.start("*", "La actualización", "todo el sistema", ["pkexec", "/usr/bin/ribbit", "update", "--progreso"],
                        { done: ok => { if (ok) { root.list = []; root.justDone = true; rest.restart() } } })
    }
    Timer { id: rest; interval: 20000; onTriggered: root.justDone = false }

    Process {
        id: proc
        // checkupdates: 0 = hay, 2 = al día, otro = no pudo mirar (sin internet): eso no es «Todo está al día»
        // «I»: el ícono de los paquetes que son una app, sacado de su .desktop (el nombre del paquete casi nunca coincide)
        command: ["sh", "-c", "l=$(checkupdates 2>/dev/null); r=$?; printf '%s\\n' \"$l\" | awk 'NF {print \"R\\t\"$1\"\\t\"$2\" → \"$4}'; "
            + "n=$(printf '%s\\n' \"$l\" | awk 'NF {print $1}'); [ -n \"$n\" ] && pacman -Ql $n 2>/dev/null | awk '$2 ~ /^\\/usr\\/share\\/applications\\/[^\\/]*[.]desktop$/' | while read -r p f; do "
            + "grep -q '^NoDisplay=true' \"$f\" || printf 'I\\t%s\\t%s\\n' \"$p\" \"$(sed -n 's/^Icon=//p' \"$f\" | head -1)\"; done; flatpak list --app --columns=application 2>/dev/null | sed 's/^/A\\t/'; flatpak remote-ls --updates --columns=name,application,version 2>/dev/null | sed 's/^/F\\t/'; [ $r = 0 ] || [ $r = 2 ]"]
        // el código de salida y el texto llegan por separado y en cualquier orden: el resultado se muestra con los dos
        property int code: -1
        property var rows: null
        function settle() {
            if (code < 0 || rows === null) return
            root.list = rows; root.failed = code !== 0; root.checked = true; root.loud = false
        }
        onStarted: { code = -1; rows = null }
        onExited: c => { code = c; settle() }
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = text.split("\n").filter(l => l).map(l => l.split("\t")), icons = {}, apps = {}
                for (const p of rows) if (p[0] === "I" && p[2] && !icons[p[1]]) icons[p[1]] = p[2]
                for (const p of rows) if (p[0] === "A") apps[p[1]] = true
                const all = rows.filter(p => p[0] !== "I" && p[0] !== "A").map(p => p[0] === "F"
                    ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: apps[p[2]] ? p[2] : "package-x-generic", update: true, app: !!apps[p[2]] }    // los componentes (Mesa, GNOME) no son apps
                    : { n: p[1], id: p[1], d: p[2], src: "repo", icon: icons[p[1]] || "package-x-generic", update: true, app: !!icons[p[1]] })
                // primero las apps, con su logo; después las piezas del sistema
                proc.rows = all.filter(a => a.app).concat(all.filter(a => !a.app))
                proc.settle()
            }
        }
    }
}
