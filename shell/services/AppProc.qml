pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Procesos de las apps: saber si una sigue corriendo sin ventanas (Steam en segundo plano,
// apps en la bandeja) y cerrarla del todo. «Salir» pide cerrar con calma (Steam con -shutdown,
// el resto con TERM) y, si a los 5 s sigue viva, la termina.
Singleton {
    id: root

    // nombre corto de una app para la persona («Archivos», no «Administrador de archivos Thunar»)
    function title(e, id) { return ({ thunar: "Archivos", kitty: "Terminal" })[String(id || e?.id || "").toLowerCase()] ?? (AppNames.label(e) || id || "") }
    // ícono de una ventana por su clase. Las del propio shell comparten clase: el suyo sale del título (si no, el verde
    // genérico de Quickshell)
    function windowIcon(cls, wtitle) {
        if (cls === "org.quickshell") return wtitle === "Anura Store" ? "anura-tienda" : wtitle === "Clips" ? "camera-video" : "preferences-system"
        return cls ? DesktopEntries.heuristicLookup(cls)?.icon ?? "" : ""
    }
    // abre una app. Quickshell no mira «Terminal=true»: las de consola (nvtop…) arrancaban sin ventana y no se veía nada
    function launch(e) {
        if (!e) return
        if (e.runInTerminal && (e.command || []).length)
            Quickshell.execDetached({ command: ["kitty", "--title", e.name].concat(e.command), workingDirectory: e.workingDirectory || Quickshell.env("HOME") })
        // en un equipo con dos gráficas, los juegos van a la dedicada (Roblox, Minecraft… abrían en la integrada). Con una
        // sola, anura-dgpu-run no cambia nada. Steam no: ya lo hace juego por juego
        else if ((e.categories || []).includes("Game") && (e.command || []).length && !/(^|\/)steam$/.test(e.command[0]))
            Quickshell.execDetached({ command: ["anura-dgpu-run"].concat(e.command), workingDirectory: e.workingDirectory || Quickshell.env("HOME") })
        else e.execute()
    }

    // ejecutable de una app del dock o del lanzador ("" si no se sabe)
    function binOf(app) {
        if (!app) return ""
        const c = (app.cmd && app.cmd.length) ? app.cmd : (app.entry && app.entry.command) ? app.entry.command : []
        if (!c.length) return ""
        // flatpak run org.x.Y  →  se busca por el id de la app
        if (c[0].endsWith("flatpak")) return c.find(a => /^[\w-]+\.[\w.-]+$/.test(a)) || ""
        // un intérprete no identifica a la app: «Salir» habría cerrado todo lo que corre con Python, Wine… Lo
        // mismo un juego de Steam (steam://rungameid/…), que apagaba Steam entero. Se cierran por sus ventanas.
        if (/^(sh|bash|env|python[\d.]*|perl|ruby|java|node|gjs|gjs-console|electron\d*|wine|wine64|kitty|xdg-open|gtk-launch|pkexec)$/.test(c[0].split("/").pop())) return c[0].endsWith("kitty") && c.length === 1 ? c[0] : ""
        if (c.some(a => a.startsWith("steam://"))) return ""
        return c[0]
    }

    // El nombre va por el entorno y no como argumento: «pgrep -f» y «pkill -f» encontraban a este mismo guion.
    // Por eso «¿sigue abierta?» siempre decía que sí y «Salir» se cerraba a sí mismo antes de terminar la app.
    // Sin un proceso con su nombre exacto se busca el programa (la palabra entera, tras un «/» o al comienzo): con
    // el nombre a secas, «Salir de Discord» cerraba también un editor con «notas-discord.txt» abierto.
    readonly property string lib: `
b="$ANURA_APP"; n=$(basename -- "$b"); r="(^|/)$(printf %s "$n" | sed 's/[^[:alnum:]_ -]/[&]/g')( |$)"; n=\${n:0:15}
esFlatpak() { case "$b" in */*) return 1 ;; *.*.*) command -v flatpak >/dev/null ;; *) return 1 ;; esac; }
alive() { if [ -z "$b" ]; then false; elif esFlatpak; then flatpak ps --columns=application 2>/dev/null | grep -qxF -- "$b"; else pgrep -x -- "$n" >/dev/null || pgrep -if -- "$r" >/dev/null; fi; }
`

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
            environment: ({ ANURA_APP: bin })
            command: ["bash", "-c", root.lib + "alive"]
            onExited: code => { cb(code === 0); destroy() }
        }
    }

    // classes: clases de sus ventanas abiertas; si la app no se deja cerrar por su nombre, se cierra el
    // proceso dueño de esas ventanas
    function quit(app, classes) {
        // el instalador corre como administrador y no se deja cerrar desde aquí sin sudo (en la sesión de prueba no pide
        // clave). Si ya está copiando el sistema no se corta: el disco quedaría a medias
        if (app && app.id === "installer") {
            Quickshell.execDetached(["sh", "-c", 'for d in /tmp/calamares-root-*; do [ -d "$d" ] && mountpoint -q "$d" && exec notify-send -a AnuraOS -i dialog-warning "Instalación de AnuraOS en curso" "Espera a que finalice. Cerrarla ahora podría dañar los datos del disco"; done; sudo -n pkill -TERM -x calamares; sleep 2; sudo -n pkill -KILL -x calamares'])
            return
        }
        const b = binOf(app)
        if (!b && !(classes || []).length) return
        Quickshell.execDetached({ environment: { ANURA_APP: b, ANURA_CLASES: (classes || []).join("\n") }, command: ["bash", "-c", root.lib + `
ventanas() { [ -n "$ANURA_CLASES" ] && hyprctl clients -j | python3 -c '
import json, os, sys
c = os.environ["ANURA_CLASES"].split("\\n")
print(*{w["pid"] for w in json.load(sys.stdin) if w["class"] in c and w["pid"] > 1})'; }
espera() { for i in 1 2 3 4 5 6 7 8 9 10; do alive || [ -n "$(ventanas)" ] || return 0; sleep 0.5; done; return 1; }
if [ "$n" = steam ]; then steam -shutdown >/dev/null 2>&1 &
elif [ -z "$b" ]; then p=$(ventanas); [ -n "$p" ] && kill -TERM $p
elif esFlatpak; then p=$(ventanas); [ -n "$p" ] && kill -TERM $p; sleep 1; flatpak kill "$b" 2>/dev/null
else pkill -TERM -x -- "$n" || pkill -TERM -if -- "$r"; fi
espera && exit 0
if [ -z "$b" ]; then :; elif esFlatpak; then flatpak kill "$b" 2>/dev/null; else pkill -KILL -x -- "$n" || pkill -KILL -if -- "$r"; fi
p=$(ventanas); [ -n "$p" ] && kill -KILL $p`] })
    }
}
