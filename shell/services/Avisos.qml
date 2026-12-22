pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../theme"

// Avisos del sistema que nadie más da:
//   · batería baja (20 %) y crítica (7 %), con un botón para ahorrar energía
//   · cargador conectado o desconectado
//   · memoria USB o disco conectado, con «Abrir» (se monta y se abre en Archivos)
//   · poco espacio en la carpeta personal (menos de 5 GB), con «Ver qué ocupa»
Singleton {
    id: root

    // ── Batería ────────────────────────────────────────────
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBat: (bat?.isLaptopBattery ?? false) && (bat?.isPresent ?? true)
    readonly property int pct: Math.round((bat?.percentage ?? 1) * 100)
    readonly property bool charging: !UPower.onBattery
    property int warned: 100             // último umbral avisado (se reinicia al cargar)
    onPctChanged: check()
    // cargador: cápsula breve bajo la isla (StatusChip), no una notificación que queda en la lista
    signal chip(string label, string icon, bool on)
    onChargingChanged: {
        if (!hasBat) return
        if (charging) warned = 100
        chip(charging ? "Cargando · " + pct + " %" : "Con batería · " + pct + " %",
             charging ? "battery-good-charging-symbolic" : "battery-good-symbolic", charging)
    }
    function check() {
        if (!hasBat || charging) return
        if (pct <= 7 && warned > 7) {
            warned = 7
            Notifs.toast("Batería crítica: " + pct + " %", "Conecta el cargador ahora: el equipo se suspenderá pronto", "battery-empty-symbolic",
                         { actions: [{ t: "Ahorrar energía", a: () => SystemStatus.setPowerProfile("power-saver") }] })
        } else if (pct <= 20 && warned > 20) {
            warned = 20
            Notifs.toast("Batería baja: " + pct + " %", "Conecta el cargador o activa el ahorro de energía", "battery-caution-symbolic",
                         { actions: [{ t: "Ahorrar energía", a: () => SystemStatus.setPowerProfile("power-saver") }] })
        }
    }

    // ── Papelera: lo que lleva más de 30 días se borra (si está activado) ──
    function cleanTrash() { if (Prefs.trashAutoClean) trashClean.running = true }
    Timer { interval: 90000; running: true; repeat: true; triggeredOnStart: false
            onTriggered: { root.cleanTrash(); interval = 6 * 3600000 } }
    Process {
        id: trashClean
        command: ["python3", "-c", `
import os, shutil, datetime, glob
base = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "Trash")
lim = datetime.datetime.now() - datetime.timedelta(days=30)
n = 0
for info in glob.glob(os.path.join(base, "info", "*.trashinfo")):
    try:
        fecha = next(l.split("=", 1)[1].strip() for l in open(info) if l.startswith("DeletionDate="))
        if datetime.datetime.fromisoformat(fecha) > lim: continue
        f = os.path.join(base, "files", os.path.basename(info)[:-10])
        if os.path.isdir(f) and not os.path.islink(f): shutil.rmtree(f)
        elif os.path.lexists(f): os.remove(f)
        os.remove(info); n += 1
    except Exception: pass
print(n)`]
        stdout: StdioCollector { onStreamFinished: { const n = parseInt(text) || 0
            if (n > 0) Notifs.toast("Papelera ordenada", n === 1 ? "Se borró 1 elemento con más de 30 días" : "Se borraron " + n + " elementos con más de 30 días", "user-trash-symbolic") } }
    }

    // ── Dispositivos de almacenamiento ─────────────────────
    // udisksctl monitor avisa cuando aparece un sistema de archivos nuevo; se espera un instante a que tenga etiqueta
    Process {
        id: monitor
        running: true
        // si se corta (p. ej. udisks se reinicia), vuelve a escuchar
        onExited: code => { if (code !== 127) relaunch.restart() }
        command: ["sh", "-c", "command -v udisksctl >/dev/null || exit 127; exec udisksctl monitor"]
        stdout: SplitParser {
            onRead: l => {
                const m = l.match(/block_devices\/(\w+): Added interface org\.freedesktop\.UDisks2\.Filesystem/)
                if (m) { info.dev = "/dev/" + m[1]; info.running = false; infoLater.restart() }
            }
        }
    }
    Timer { id: relaunch; interval: 5000; onTriggered: monitor.running = true }
    Timer { id: infoLater; interval: 1200; onTriggered: info.running = true }
    Process {
        id: info
        property string dev: ""
        // solo particiones con sistema de archivos, que no sean del propio sistema
        command: ["lsblk", "-Pno", "FSTYPE,LABEL,SIZE,TYPE", dev]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = k => { const m = text.match(new RegExp(k + '="([^"]*)"')); return m ? m[1] : "" }
                const fs = v("FSTYPE"), label = v("LABEL"), size = v("SIZE")
                if (!fs || fs === "swap" || fs.endsWith("_member")) return
                const dev = info.dev
                Notifs.cue("device-added")
                Notifs.toast("Dispositivo conectado", (label || dev.replace("/dev/", "")) + " · " + size, "drive-removable-media-symbolic", {
                    actions: [
                        { t: "Abrir", a: () => Quickshell.execDetached(["sh", "-c", 'p=$(lsblk -no MOUNTPOINT "$1" | head -1); [ -n "$p" ] || p=$(udisksctl mount -b "$1" | sed -n "s/.* at \\(.*\\)$/\\1/p"); [ -n "$p" ] && exec thunar "$p"', "abrir", dev]) },
                        { t: "Expulsar", a: () => Quickshell.execDetached(["sh", "-c", 'udisksctl unmount -b "$1" >/dev/null 2>&1; udisksctl power-off -b "$1" >/dev/null 2>&1; notify-send -a AnuraOS "Ya puedes quitarlo" "$1"', "expulsar", dev]) }
                    ],
                    tap: () => Quickshell.execDetached(["sh", "-c", 'p=$(lsblk -no MOUNTPOINT "$1" | head -1); [ -n "$p" ] || p=$(udisksctl mount -b "$1" | sed -n "s/.* at \\(.*\\)$/\\1/p"); [ -n "$p" ] && exec thunar "$p"', "abrir", dev])
                })
            }
        }
    }

    // ── Horarios: modo oscuro y luz nocturna automáticos ──
    // solo cambian al cruzar la hora: si el usuario los cambia a mano, se respeta hasta el próximo cruce
    property int lastDark: -1
    property int lastNight: -1
    function schedule() {
        const h = Clock.now.getHours()
        const dark = (h >= 19 || h < 7) ? 1 : 0, night = (h >= 20 || h < 7) ? 1 : 0
        if (Prefs.autoDark && dark !== lastDark) ThemeFade.set(dark === 1)
        if (Prefs.autoNightLight && night !== lastNight) SystemStatus.setNightLight(night === 1)
        lastDark = dark; lastNight = night
    }
    readonly property int hour: Clock.now.getHours()
    onHourChanged: schedule()
    property bool _ad: Prefs.autoDark
    on_AdChanged: { lastDark = -1; schedule() }
    property bool _an: Prefs.autoNightLight
    on_AnChanged: { lastNight = -1; schedule() }

    // ── Espacio en disco ───────────────────────────────────
    property bool diskWarned: false
    Timer { interval: 10 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: df.running = true }
    Process {
        id: df
        command: ["sh", "-c", "df -Pk \"$HOME\" | awk 'NR==2 {print $4}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const freeGb = parseInt(text) / 1048576
                // la sesión live vive en RAM: ahí el aviso no ayuda
                if (isNaN(freeGb) || Quickshell.env("USER") === "liveuser") return
                if (freeGb < 5 && !root.diskWarned) {
                    root.diskWarned = true
                    Notifs.toast("Queda poco espacio", "Solo " + freeGb.toFixed(1) + " GB libres en tu carpeta personal", "drive-harddisk-symbolic", {
                        actions: [{ t: "Ver qué ocupa", a: () => Quickshell.execDetached(["baobab"]) },
                                  { t: "Vaciar papelera", a: () => Notifs.emptyTrash() }]
                    })
                } else if (freeGb > 8) root.diskWarned = false
            }
        }
    }
}
