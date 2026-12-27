pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"

// Fondo animado (.mp4 / .webm / .mkv) con mpvpaper, en la capa de fondo bajo el shell.
//   · Solo corre con un video elegido: con una imagen de fondo no hay ningún proceso.
//   · Decodifica por hardware cuando se puede (hwdec=auto-safe), sin audio y en bucle.
//   · Se pausa (por el socket IPC de mpv) con una ventana a pantalla completa o maximizada,
//     en el Modo Juego, con la batería baja sin cargador o con la pantalla bloqueada.
//   · La primera vez instala mpvpaper si falta (viene en la ISO). Del video se saca
//     un cuadro (fondo-video-….jpg) que hace de fondo fijo para el bloqueo, hyprlock y los colores.
// Se elige con clic derecho en Archivos › «Usar como fondo animado» (ipc call wallpaper video <ruta>).
Singleton {
    id: root

    property string video: ""                     // ruta del video en uso ("" = fondo de imagen)
    readonly property bool playing: player.running && sock.connected
    property bool locked: false                   // la cortina de bloqueo lo avisa
    property string status: ""                    // mensaje de la última preparación (para Personalizar)
    // el cuadro fijo lleva un nombre nuevo por video: con el mismo, la imagen ya cargada no cambiaba
    readonly property string posterBase: Quickshell.env("HOME") + "/.local/state/anura/fondo-video"
    function isPoster(p) { return p.startsWith(posterBase) }
    readonly property string sockPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/anura-mpv.sock"

    readonly property bool shouldPause: (Hyprland.focusedWorkspace?.hasFullscreen ?? false) || SystemStatus.gameMode || locked
        || (SystemStatus.hasBattery && SystemStatus.battery > 0 && SystemStatus.battery <= 0.2 && !SystemStatus.charging)
    onShouldPauseChanged: sendPause()
    function sendPause() {
        if (!sock.connected) return
        sock.write('{"command":["set_property","pause",' + (shouldPause ? "true" : "false") + ']}\n')
        sock.flush()
    }

    // videos disponibles: Vídeos/Fondos, Imágenes/Fondos y los de AnuraOS, con su miniatura (se saca una vez)
    property var list: []                         // [{ path, name, thumb }]
    readonly property bool scanning: scan.running
    function rescan() { if (!scan.running) scan.running = true }
    Process {
        id: scan
        command: ["sh", "-c", 'c="${XDG_CACHE_HOME:-$HOME/.cache}/anura/videos"; mkdir -p "$c"; '
            + 'for d in "$(xdg-user-dir VIDEOS 2>/dev/null)/Fondos" "$HOME/Imágenes/Fondos" "$HOME/Pictures/Wallpapers" "$1"; do find "$d/" -maxdepth 1 -type f 2>/dev/null; done '
            + '| grep -iE "\\.(mp4|webm|mkv|mov)$" | sort -u | head -60 | while IFS= read -r f; do t="$c/$(printf %s "$f$(stat -c %Y "$f")" | md5sum | cut -c1-32).jpg"; '
            + '[ -s "$t" ] || ffmpeg -nostdin -y -loglevel error -ss 1 -i "$f" -frames:v 1 -vf scale=480:-2 "$t" 2>/dev/null; printf "%s\\t%s\\n" "$f" "$t"; done', "sh", Wallpaper.assetsDir]
        stdout: StdioCollector { onStreamFinished: root.list = text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { path: f[0], name: Wallpaper.prettyName(f[0]), thumb: f[1] } }) }
    }

    // elegir un video: instala mpvpaper si falta, saca el cuadro fijo y lo deja corriendo
    function use(path) {
        if (!/\.(mp4|webm|mkv|mov)$/i.test(path)) { status = "El archivo no es un video compatible (.mp4, .webm, .mkv)"; return }
        status = "Preparando el fondo animado…"
        prep.running = false              // otro video todavía preparándose: ya no se quiere
        const poster = posterBase + "-" + Date.now() + ".jpg"
        prep.command = ["sh", "-c",
            'command -v mpvpaper >/dev/null || { echo falta; exit; }; '
            + 'mkdir -p "$(dirname "$2")"; ffmpeg -y -loglevel error -ss 1 -i "$1" -frames:v 1 -vf "scale=1920:-2" "$2" 2>/dev/null '
            + '|| ffmpeg -y -loglevel error -i "$1" -frames:v 1 -vf "scale=1920:-2" "$2" 2>/dev/null; [ -s "$2" ] && echo listo || echo sincuadro',
            "sh", path, poster]
        prep.pending = path; prep.poster = poster
        prep.running = true
    }
    function stop() { video = ""; status = ""; save(); killAll() }

    Process {
        id: prep
        property string pending: ""
        property string poster: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const r = this.text.trim()
                if (r === "") return          // cancelado: se eligió otro video
                if (r === "falta") {
                    const v = prep.pending
                    root.status = "Instalando los componentes para fondos animados…"
                    if (!StoreTask.repo("mpvpaper", "Fondos animados", { ok: ["Fondos animados disponibles", "Aplicando el video"],
                        done: ok => { if (ok) root.use(v); else root.status = "No se pudo instalar mpvpaper. Comprueba tu conexión" } })) root.status = "Instalación de componentes en curso"
                    return
                }
                root.video = prep.pending
                root.status = ""
                if (r === "listo") {
                    Wallpaper.set(prep.poster, true)
                    // los cuadros de videos anteriores ya no se usan
                    Quickshell.execDetached(["find", root.posterBase.replace(/\/[^\/]*$/, ""), "-maxdepth", "1", "-name", "fondo-video*.jpg", "!", "-name", prep.poster.split("/").pop(), "-delete"])
                }
                root.save()
                if (root.mate(root.video)) Wallpaper.syncMode(root.video)
            }
        }
    }

    // los de AnuraOS van en pareja (lago-dia.mp4, lago-noche.mp4): siguen al modo claro y oscuro
    function mate(p) {
        const m = p.startsWith(Wallpaper.assetsDir + "/") && p.match(/^(.*-)(dia|noche)(\.mp4)$/)
        return m ? m[1] + (m[2] === "dia" ? "noche" : "dia") + m[3] : ""
    }
    Connections {
        target: Theme
        function onIsDarkChanged() {
            const m = root.mate(root.video)
            if (m && Theme.isDark !== root.video.endsWith("-noche.mp4")) root.use(m)
        }
    }

    // mpvpaper se lanza a mano y no con `running` enlazado: si no, arranca antes de que el comando
    // tenga la ruta nueva. mpvpaper solo atiende SIGTERM en su próximo cuadro, y tapado o en pausa no
    // llega nunca: por eso, antes de lanzar y al quitar el video, se cierra el nuestro (también uno que
    // haya quedado de un shell anterior) y a los 0,5 s se fuerza. Se buscan solo procesos llamados
    // exactamente «mpvpaper» con nuestro socket: un patrón sobre la línea completa encontraría al sh.
    readonly property string killOld: 'mine() { for p in $(pgrep -x mpvpaper); do grep -qa anura-mpv /proc/$p/cmdline && echo $p; done; }; '
        + 'o=$(mine); [ -n "$o" ] && { kill $o; sleep 0.5; o=$(mine); [ -n "$o" ] && kill -9 $o; }; '
    function killAll() { Quickshell.execDetached(["sh", "-c", killOld + "true"]) }
    property int fails: 0
    property bool expectExit: false     // la salida que viene la pedimos nosotros: no es una caída
    function launch() {
        // ya hay un video andando: el mismo reproductor pasa al nuevo, sin cerrarse ni dejar la pantalla negra
        if (video !== "" && player.running && sock.connected) {
            sock.write(JSON.stringify({ command: ["loadfile", video, "replace"] }) + "\n"); sock.flush()
            return
        }
        if (player.running) { expectExit = true; player.running = false }
        sock.connected = false
        if (video === "" || fails >= 3) return
        player.command = ["sh", "-c", killOld + 'exec mpvpaper -l background -o "$1" ALL "$2"', "sh",
                          "no-audio loop-file=inf hwdec=auto-safe panscan=1.0 input-ipc-server=" + sockPath, video]
        player.running = true
    }
    onVideoChanged: { fails = 0; Qt.callLater(launch) }
    Process {
        id: player
        onRunningChanged: {
            if (running) { sockTry.tries = 0; sockTry.restart(); return }
            sock.connected = false
            if (root.expectExit) { root.expectExit = false; return }
            // se cayó solo: reintenta hasta 3 veces seguidas
            if (root.video !== "" && root.fails < 3) { root.fails++; restartLater.restart() }
        }
    }
    Timer { id: restartLater; interval: 2000; onTriggered: root.launch() }

    Socket {
        id: sock
        path: root.sockPath
        onConnectedChanged: if (connected) { root.fails = 0; root.sendPause() }
    }
    // el socket aparece un instante después de lanzar mpvpaper
    Timer {
        id: sockTry
        interval: 400; repeat: true
        property int tries: 0
        onTriggered: {
            if (sock.connected || !player.running || ++tries > 25) { stop(); tries = 0; return }
            sock.connected = true
        }
    }

    // se guarda junto al resto del estado del fondo
    function save() { file.setText(JSON.stringify({ video: video })) }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/anura/fondo-video.json"
        printErrors: false
        onLoaded: { try { root.video = JSON.parse(text()).video || "" } catch (e) { /* dañado: queda la imagen */ } }
    }
}
