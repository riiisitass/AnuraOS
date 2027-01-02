pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lo que la Tienda está instalando, quitando o actualizando. Corre sin terminal (scripts/desktop/anura-progreso,
// que lee el porcentaje de pacman y flatpak) y vive aquí, no en Store.qml: esa ventana se descarga de la memoria al
// cerrarla, y así la tarea sigue y al volver a abrir la Tienda se ve por dónde va.
Singleton {
    id: root
    property string busyId: ""        // id de la app · "*" todo el sistema
    property string busyVerb: ""      // "La instalación" · "La desinstalación" · "La actualización"
    property string name: ""
    property string phase: ""         // «Descargando…»
    property real progress: 0         // 0..1
    property string detail: ""        // «5,2 MB/s · quedan 0:12»
    property real moved: 0            // cuándo avanzó por última vez (ms)
    property bool cancelable: false
    readonly property bool active: busyId !== ""
    signal finished()
    signal ended(string id, string verb, string result)      // result: ok · err · cancelado
    property var _end: []

    // Una a la vez; las demás esperan en la cola. false si esa ya está en marcha o esperando.
    // opts: { ok: [título, texto] del aviso final (sin texto, el que dé la tarea), started: texto al empezar, done: función(salió bien) }
    property var queue: []
    property var _opts: ({})
    // un pack es una sola tarea con varias apps adentro: opts.ids
    function has(t, id) { return t.id === id || !!t.opts && (t.opts.ids || []).indexOf(id) >= 0 }
    function isBusy(id) { return busyId !== "" && has({ id: busyId, opts: _opts }, id) }
    function isQueued(id) { return queue.some(t => has(t, id)) }
    function unqueue(id) {
        queue = queue.map(t => {
            if (t.id === id || !has(t, id)) return t
            const left = t.opts.ids.filter(x => x !== id)
            return left.length ? _many(left) : { id: id }        // sin nada adentro: se va con el filtro de abajo
        }).filter(t => t.id !== id)
    }
    readonly property int waiting: queue.reduce((n, t) => n + (t.opts && t.opts.ids ? t.opts.ids.length : 1), 0)
    function _many(ids) { return { id: "pack:" + ids.join(","), verb: "La instalación", name: ids.length === 1 ? "1 app" : ids.length + " apps",
        command: ["pkexec", "/usr/bin/ribbit", "tienda", "instalar-varias", ids.join(","), "--progreso"], opts: { ids: ids, quiet: true, ok: ["Apps instaladas", ""] } } }
    // varias apps a la vez: las del repositorio van juntas (una sola contraseña) y las de Flathub, una tras otra
    function startMany(apps) {
        const l = apps.filter(a => !isBusy(a.id) && !isQueued(a.id)), repo = l.filter(a => a.src === "repo").map(a => a.id)
        if (!l.length) return
        if (repo.length) { const t = _many(repo); start(t.id, t.verb, t.name, t.command, t.opts) }
        for (const a of l) if (a.src === "flatpak") start(a.id, "La instalación", a.n, ["/usr/bin/ribbit", "tienda", "instalar", "flatpak", a.id, "--progreso"], { quiet: true })
        Notifs.toast(l.length === 1 ? "Instalando 1 app" : "Instalando " + l.length + " apps", "Puedes seguir usando el equipo durante la instalación", "folder-download-symbolic")
    }
    function start(id, verb, name, command, opts) {
        if (isBusy(id) || isQueued(id)) return false
        if (busyId !== "") {
            queue = queue.concat([{ id: id, verb: verb, name: name, command: command, opts: opts }])
            if (!opts || !opts.quiet) Notifs.toast(name + " espera su turno", "Comenzará al finalizar: " + root.name, "document-open-recent-symbolic")
            return true
        }
        busyVerb = verb; root.name = name; phase = "Preparando"; progress = 0; detail = ""; moved = Date.now(); cancelable = true; _end = []
        busyId = id; _opts = opts || {}
        if (_opts.started) Notifs.toast(name, _opts.started, "emblem-system-symbolic")
        proc.command = ["anura-progreso"].concat(command)
        proc.running = true
        return true
    }
    // Quickshell se recarga al cambiar sus archivos. Si pasa en plena actualización se pierde de vista la tarea, y con la
    // pantalla bloqueada la abriría: mientras tanto no los mira, y al terminar se recarga una sola vez si cambiaron.
    property bool locked: false          // lo pone modules/lock/LockScreen.qml
    readonly property bool hold: locked || active || queue.length > 0 || SystemStatus.recording || SystemStatus.converting || SystemStatus.importing   // la recarga cortaba el video o la copia
    // huella de los archivos al empezar: comparar fechas con el reloj fallaba desde el USB (con la hora atrasada todo
    // parecía recién cambiado y el escritorio se recargaba tras cada instalación)
    property string _print: ""
    readonly property var _printCmd: ["sh", "-c", "find -L \"$1\" -name '*.qml' -printf '%p %s %C@\\n' | sort | cksum", "sh", Quickshell.shellDir]
    Timer { id: iconLater; interval: 4000; onTriggered: IconIndex.rescan() }
    Process { id: before; command: root._printCmd; stdout: StdioCollector { onStreamFinished: root._print = text.trim() } }
    onHoldChanged: {
        if (!hold) { settle.restart(); return }
        settle.stop()
        if (Quickshell.watchFiles) { Quickshell.watchFiles = false; _print = ""; before.running = true }
    }
    Timer { id: settle; interval: 8000; onTriggered: stale.running = true }      // da tiempo a ver el resultado
    Process {
        id: stale
        command: root._printCmd
        stdout: StdioCollector { onStreamFinished: { if (root.hold) return; Quickshell.watchFiles = true; if (root._print !== "" && text.trim() !== root._print) Quickshell.reload(false) } }
    }

    function cancel() { if (proc.running && cancelable) proc.write("cancelar\n") }

    Timer {
        id: next; interval: 300
        onTriggered: if (root.busyId === "" && root.queue.length) { const t = root.queue[0]; root.queue = root.queue.slice(1); root.start(t.id, t.verb, t.name, t.command, t.opts) }
    }
    // ── Tareas que no son de la Tienda, también sin terminal ──
    function repo(id, name, opts) { return start(id, "La instalación", name, ["pkexec", "/usr/bin/ribbit", "tienda", "instalar", "repo", id, "--progreso"], opts) }
    // con pacman o el instalador a medias se avisa y se puede insistir. Trozo de sh que va antes de la orden
    function guard(verb, sleeping) {
        return 'if { [ -e /var/lib/pacman/db.lck ] && pgrep -x pacman >/dev/null; } || pgrep -x calamares >/dev/null; then r=$(notify-send -a AnuraOS -u critical -i dialog-warning-symbolic -A si="' + verb + ' de todos modos" '
            + '"Instalación en curso" "' + (sleeping ? "Se detendrá mientras el equipo esté suspendido y podría fallar" : "Interrumpirla puede dañar el sistema") + '. Espera a que finalice"); [ "$r" = si ] || exit 0; fi; '
    }
    // «apagar en 30 minutos» puede vencer a mitad de una actualización: se corre 5 minutos mientras siga en marcha
    Timer {
        interval: 30000; repeat: true; running: root.active; triggeredOnStart: true
        onTriggered: Quickshell.execDetached(["sh", "-c", 'f=/run/systemd/shutdown/scheduled; [ -r "$f" ] || exit 0; u=$(sed -n "s/^USEC=//p" "$f"); grep -q "^MODE=poweroff" "$f" || exit 0; '
            + '[ $((u / 1000000 - $(date +%s))) -lt 90 ] && shutdown -h +5 && notify-send -a AnuraOS -i system-shutdown-symbolic "Apagado aplazado 5 minutos" "Hay una instalación en curso"'])
    }
    // si otra app lo impide (una copia, una llamada), se dice cuál: antes el botón parecía no hacer nada
    function sleepCmd() {
        return guard("Suspender", true) + 'e=$(systemctl suspend 2>&1) && exit 0; q=$(systemd-inhibit --list --no-legend --mode=block 2>/dev/null | grep -w sleep | awk \'{print $1}\' | sort -u | paste -sd, | sed "s/,/, /g"); '
            + '[ -n "$q" ] && e="Lo impide $q. Cierra esa app e inténtalo de nuevo"; notify-send -a AnuraOS -i dialog-warning-symbolic "No se pudo suspender" "$e"'
    }
    function suspend() { Quickshell.execDetached(["sh", "-c", sleepCmd()]) }
    function cleanup() { return start("tarea:limpiar", "La limpieza", "Liberar espacio", ["pkexec", "/usr/bin/ribbit", "clean", "--progreso"], { ok: ["Limpieza terminada", ""], started: "Se eliminarán paquetes, registros e instantáneas antiguas" }) }
    function repairBoot() { return start("tarea:arranque", "La reparación", "Reparar el arranque", ["pkexec", "/usr/bin/ribbit", "boot-repair", "--progreso"], { ok: ["Reparación del arranque finalizada", ""] }) }
    property bool rebootPending: false      // se volvió a un punto anterior y falta reiniciar
    function restorePoint(id) { return start("tarea:punto", "La restauración", "Restaurar un punto anterior", ["pkexec", "/usr/bin/ribbit", "rollback", id, "--progreso"],
        { ok: ["Punto restaurado", "Reinicia el equipo para finalizar"], done: ok => { if (ok) rebootPending = true } }) }
    function styleBoot(args) { return start("tarea:aspecto-arranque", "El cambio", "El arranque", ["pkexec", "/usr/bin/ribbit", "arranque", "--progreso"].concat(args), { ok: ["Arranque personalizado", ""] }) }
    function repairDrivers() { return start("tarea:drivers", "La reparación", "Reparar controladores", ["pkexec", "/usr/bin/ribbit", "update", "--drivers", "--progreso"], { ok: ["Controladores reparados", ""], started: "Actualiza el sistema y reinstala los controladores de la gráfica" }) }
    function installPhone() { return start("kdeconnect", "La instalación", "Tu celular", ["pkexec", "/usr/lib/anura/instalar-celular"],
        { ok: ["KDE Connect instalado", "Instala KDE Connect en el celular y empareja los dispositivos"], started: "Instalando KDE Connect (unos 26 MB)", done: ok => { if (ok) Prefs.set("phone", true) } }) }
    function uninstall(id, name) { return start(id, "La desinstalación", name, ["anura-desinstalar", id], { started: "Desinstalando…" }) }

    Process {
        id: proc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: l => {
                const f = l.split("\t")
                if (f[0] !== "dato" || f[1] !== root.detail) root.moved = Date.now()
                if (f[0] === "pct") root.progress = parseInt(f[1]) / 100
                else if (f[0] === "dato") root.detail = f[1]
                else if (f[0] === "paso") { root.detail = ""; root.phase = f[1].replace(/^(\S+) [\w.+-]+$/, "$1") }   // sin el id del paquete
                else if (f[0] === "cancelable") root.cancelable = f[1] === "1"
                else if (f[0] === "fin") root._end = f.slice(1)
            }
        }
        onExited: {
            const r = root._end[0] || "err", n = root.name, id = root.busyId, o = root._opts
            const done = ({ "La instalación": "instalada", "La desinstalación": "desinstalada" })[root.busyVerb] || "actualizada"
            const verb = root.busyVerb
            root.busyId = ""
            // lo recién instalado trae su ícono: se busca de nuevo, ahora y un momento después (Flatpak exporta al final)
            if (r === "ok" && verb === "La instalación") { IconIndex.rescan(); iconLater.restart() }
            if (r === "ok" && o.ok) Notifs.toast(o.ok[0], o.ok[1] || root._end[1] || "", "emblem-ok-symbolic")
            else if (r === "ok") Notifs.toast(id === "*" ? "Sistema actualizado" : n + " " + done, id === "*" ? (/^Reinicia/.test(root._end[1] || "") ? root._end[1] : "Actualización completada") : done === "instalada" ? "Lista para usar" : "", "emblem-ok-symbolic")
            else if (r === "err") Notifs.toast("No se pudo completar: " + n, root._end[1] || "", "dialog-warning-symbolic",
                { actions: [{ t: "Ver detalles", a: () => Quickshell.execDetached(["sh", "-c", 'xdg-open "${XDG_CACHE_HOME:-$HOME/.cache}/anura/tienda.log"']) }] })
            root.finished(); root.ended(id, verb, r)
            if (o.done) o.done(r === "ok")
            next.restart()
        }
    }
}
