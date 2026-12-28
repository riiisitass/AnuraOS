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
    property int step: 0                 // paso de la búsqueda: 0 repositorios · 1 apps instaladas · 2 Flathub
    property real since: 0               // cuándo empezó (ms)
    // una revisión de fondo (al abrir la Tienda, al terminar de instalar algo) no interrumpe lo que se está viendo
    property bool loud: false
    signal settled()                     // terminó una búsqueda, con o sin éxito
    readonly property bool checking: proc.running && (loud || !checked)
    readonly property bool updating: StoreTask.busyId === "*"
    // idle · searching · found · none · error · downloading · installing · done (components/UpdateStage.qml y UpdateSystem.qml los dibujan)
    readonly property string state: updating ? (/^Instal/.test(StoreTask.phase) ? "installing" : "downloading")
        : justDone ? "done" : checking ? "searching" : failed ? "error" : !checked ? "idle" : list.length ? "found" : "none"

    // las piezas del sistema no traen logo: uno según lo que son
    function sysIcon(n) {
        return /^(anura|ribbit|calamares)/.test(n) ? "anura-tienda" : /^(linux|amd-ucode|intel-ucode|nvidia|mesa|lib32-mesa|vulkan)/.test(n) ? "cpu"
            : /(font|ttf|otf)/.test(n) ? "preferences-desktop-font" : /(pipewire|wireplumber|alsa|pulse)/.test(n) ? "audio-card"
            : /(network|wpa|bluez|iwd|curl|openssh)/.test(n) ? "preferences-system-network" : "package-x-generic"
    }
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
        command: ["sh", "-c", "echo 'P\t0'; l=$(timeout -k 5 90 checkupdates 2>/dev/null); r=$?; [ $r = 0 ] || [ $r = 2 ] || { printf 'Z\\t%s\\n' $r; exit; }; echo 'P\t1'; printf '%s\\n' \"$l\" | awk 'NF {print \"R\\t\"$1\"\\t\"$2\" → \"$4}'; "
            + "n=$(printf '%s\\n' \"$l\" | awk 'NF {print $1}'); [ -n \"$n\" ] && pacman -Ql $n 2>/dev/null | awk '$2 ~ /^\\/usr\\/share\\/applications\\/[^\\/]*[.]desktop$/' | while read -r p f; do "
            + "grep -q '^NoDisplay=true' \"$f\" || printf 'I\\t%s\\t%s\\n' \"$p\" \"$(sed -n 's/^Icon=//p' \"$f\" | head -1)\"; done; flatpak list --app --columns=application 2>/dev/null | sed 's/^/A\\t/'; echo 'P\t2'; timeout -k 5 60 flatpak remote-ls --updates --columns=name,application,version 2>/dev/null | sed 's/^/F\\t/'; echo 'Z\t0'"]
        // «P»: va en el paso n · «Z»: terminó, con su código. Con tope de tiempo: con la red colgada buscaba sin fin
        property var lines: []
        property bool said: false
        onStarted: { late.stop(); said = false; lines = []; root.step = 0; root.since = Date.now() }
        // si murió sin decir cómo le fue, no se queda buscando
        onExited: if (!said) late.restart()
        stdout: SplitParser {
            onRead: l => {
                const f = l.split("\t")
                if (f[0] === "P") root.step = +f[1]
                else if (f[0] === "Z") proc.settle(f[1] === "0")
                else if (l) proc.lines.push(f)
            }
        }
        function settle(ok) {
            late.stop(); said = true
            const rows = lines, icons = {}, apps = {}
            for (const p of rows) if (p[0] === "I" && p[2] && !icons[p[1]]) icons[p[1]] = p[2]
            for (const p of rows) if (p[0] === "A") apps[p[1]] = true
            const all = rows.filter(p => p[0] !== "I" && p[0] !== "A").map(p => p[0] === "F"
                ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: apps[p[2]] ? p[2] : "package-x-generic", update: true, app: !!apps[p[2]] }    // los componentes (Mesa, GNOME) no son apps
                : { n: p[1], id: p[1], d: p[2], src: "repo", icon: icons[p[1]] || "package-x-generic", update: true, app: !!icons[p[1]] })
            // el firmware viene partido en unos 20 paquetes («linux-firmware-…»): se muestra como uno solo
            const fw = all.filter(a => /^linux-firmware/.test(a.id)), rest = all.filter(a => !a.app && !/^linux-firmware/.test(a.id))
            for (const a of rest) if (a.src === "repo") a.icon = root.sysIcon(a.id)
            if (fw.length) rest.unshift({ n: "Firmware de tus dispositivos", id: "linux-firmware", d: fw.length === 1 ? fw[0].d : fw.length + " paquetes: Wi-Fi, gráfica, Bluetooth…", src: "repo", icon: "cpu", update: true, app: false })
            // primero las apps, con su logo; después las piezas del sistema
            root.list = all.filter(a => a.app).concat(rest)
            root.failed = !ok; root.checked = true; root.loud = false
            if (!ok) SystemStatus.recheckNet()
            root.settled()
        }
    }
    Timer { id: late; interval: 500; onTriggered: proc.settle(false) }
}
