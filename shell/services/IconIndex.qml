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

    // Mapa canónico de iconos squircle unificados (shell/assets/icons/*.png).
    // Se priorizan sobre iconos crudos de terceros/Flatpak para mantener una sola familia visual.
    readonly property var overrides: ({
        "anura-archivos": "anura-archivos", "anura-tienda": "anura-tienda",
        "anura-terminal": "anura-terminal", "anura-instalar": "anura-instalar",
        "anura-personalizar": "anura-personalizar", "preferences-system": "anura-personalizar",
        "anura-clips": "anura-clips", "anura-notas": "anura-notas",
        "org.gnome.texteditor": "anura-notas", "gnome-text-editor": "anura-notas",
        "heroic": "anura-heroic", "com.heroicgameslauncher.hgl": "anura-heroic",
        "heroic-games-launcher": "anura-heroic", "heroic-games-launcher-bin": "anura-heroic",
        "lutris": "anura-lutris", "net.lutris.lutris": "anura-lutris",
        "rog-control-center": "anura-rog", "asus_notif_daemon": "anura-rog",
        "sober": "anura-sober", "sober_services": "anura-sober", "org.vinegarhq.sober": "anura-sober",
        "celluloid": "anura-video", "io.github.celluloid_player.celluloid": "anura-video",
        "mpv": "anura-video", "io.mpv.mpv": "anura-video",
        "vlc": "anura-vlc", "org.videolan.vlc": "anura-vlc",
        "rhythmbox": "anura-music", "org.gnome.rhythmbox3": "anura-music",
        "elisa": "anura-music", "org.kde.elisa": "anura-music",
        "strawberry": "anura-music", "org.strawberrymusicplayer.strawberry": "anura-music",
        "spotify": "anura-spotify", "com.spotify.client": "anura-spotify", "spotify-launcher": "anura-spotify",
        "obs": "anura-obs", "obs-studio": "anura-obs", "com.obsproject.studio": "anura-obs",
        "bottles": "anura-bottles", "com.usebottles.bottles": "anura-bottles",
        "prismlauncher": "anura-prism", "org.prismlauncher.prismlauncher": "anura-prism",
        "protonplus": "anura-proton", "com.vysp3r.protonplus": "anura-proton",
        "net.davidotek.pupgui2": "anura-proton", "goverlay": "anura-proton",
        "io.github.benjamimgois.goverlay": "anura-proton",
        "btrfs-assistant": "anura-btrfs", "nwg-displays": "anura-displays",
        "satty": "anura-satty", "com.gabm.satty": "anura-satty",
        "localsend": "anura-localsend", "org.localsend.localsend_app": "anura-localsend",
        "missioncenter": "anura-monitor", "mission-center": "anura-monitor",
        "io.missioncenter.missioncenter": "anura-monitor",
        "pavucontrol": "anura-audio", "org.pulseaudio.pavucontrol": "anura-audio",
        "easyeffects": "anura-audio", "com.github.wwmm.easyeffects": "anura-audio",
        "nm-connection-editor": "anura-network",
        "baobab": "anura-disks", "org.gnome.baobab": "anura-disks",
        "gnome-disk-utility": "anura-disks", "org.gnome.diskutility": "anura-disks", "gparted": "anura-disks",
        "file-roller": "anura-archive", "org.gnome.fileroller": "anura-archive",
        "flatseal": "anura-flatseal", "com.github.tchx84.flatseal": "anura-flatseal",
        "system-config-printer": "anura-printer", "cups": "anura-printer"
    })
    function override(name) {
        if (!name) return ""
        const k = String(name).toLowerCase().replace(/\.desktop$/, "")
        if (k.endsWith("-symbolic")) return ""
        const f = overrides[k]
        return f ? Qt.resolvedUrl("../assets/icons/" + f + ".png") : ""
    }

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
    // recién instalada desde la Tienda: se vuelve a buscar (un ícono pedido antes de que Flatpak lo exportara
    // quedaba marcado como inexistente y la app salía sin ícono un buen rato)
    function rescan() { _missed = ({}); appScan.running = false; appScan.running = true }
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
