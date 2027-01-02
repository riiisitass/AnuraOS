import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"
import "../../services/WinWords.js" as WinWords

// Anura Store (Figma Frame 13): buscador, filtros Todos/Flatpak/Repo,
// destacados, grilla de apps con su origen y estado. Busca de verdad en
// pacman y Flathub; instalar muestra el avance en el botón y deja cancelar.
// Abrir: qs … ipc call app store
AppWindow {
    id: win
    heading: "Anura Store"
    sidebarWidth: width < 1150 ? 228 : 300

    property string cat: "inicio"
    property string source: "todos"          // todos | flatpak | repo
    property string query: ""
    property var installed: ({})             // id/pkg → "repo" | "flatpak"
    property bool installedReady: false      // hasta saberlo no hay botones: decían «Instalar» en apps ya instaladas
    property int total: 0
    property var results: []                 // búsqueda real
    readonly property var updates: Updates.list
    // «Desde Windows»: las apps que tenías en Windows (anura-windows lee la partición en solo lectura)
    property var fromWindows: []
    property bool _winScanned: false

    // cada vez que se abre: búsqueda limpia y foco en el buscador
    function show(text) { if (text === "desde-windows") { _wantWindows = true; text = ""; openWindows() }
                          if (text === "actualizaciones" || text === "instaladas" || text === "packs") { if (text === "actualizaciones") _searched = true; cat = text; text = ""; q.text = "" } query = text || ""; if (q) q.text = query; open(); refresh(); focusLater.restart() }
    // llega desde Personalizar › Desde Windows: la sección se abre cuando termina de mirar qué apps había
    property bool _wantWindows: false
    property bool _winDone: false
    function openWindows() {
        if (!_wantWindows || !_winDone) return
        _wantWindows = false
        if (fromWindows.length) cat = "windows"
        else Notifs.toast("No se reconocieron programas de Windows", "Busca una app por su nombre para encontrarla o ver una alternativa", "system-software-install-symbolic")
    }
    Timer { id: focusLater; interval: 120; onTriggered: q.forceActiveFocus() }
    function refresh() { inst.running = true; count.running = true; Updates.check(); updateCatalog(1440)
                         SystemStatus.checkMetered()
                         if (!_winScanned) { _winScanned = true; winScan.running = true } }
    Process {
        id: winScan
        command: ["anura-windows"]
        // si la app ya está en el catálogo, se usa esa ficha (ícono, otra fuente, paquetes alternativos)
        stdout: StdioCollector { onStreamFinished: {
            let l = []
            try { l = JSON.parse(text) } catch (e) { return }       // lo avisa onExited
            win.fromWindows = l.map(a => { const c = win.catalog.find(x => x.id === a.id); return c ? Object.assign({}, c, { d: a.d, from: a.from, featured: false }) : a })
        } }
        // antes la sección «Desde Windows» simplemente no aparecía
        onExited: code => { win._winDone = true; if (code === 0) Qt.callLater(win.openWindows); else win._wantWindows = false; if (code !== 0) Notifs.toast("No se pudieron consultar las apps de Windows", "La Tienda sigue disponible. Para intentarlo de nuevo, cierra sesión y vuelve a entrar", "dialog-information-symbolic") }
    }

    // catálogo: la lista de abajo más la curada de ribbit (tienda-curada.tsv), sin repetir apps
    property var curated: []
    readonly property var catalog: {
        const seen = {}
        for (const a of base) { seen[a.id] = true; for (const x of a.alt ?? []) seen[x] = true; if (a.other) seen[a.other.id] = true }
        return base.concat(curated.filter(a => !seen[a.id]))
    }
    FileView {
        path: "/usr/lib/ribbit/tienda-curada.tsv"
        onLoaded: { win.packs = text().split("\n").map(l => l.split("\t")).filter(p => p[0] === "coleccion" && p[3]).map(p => ({ key: p[1], t: p[2], ids: p[3].split(",") }))
                    win.curated = text().split("\n").map(l => l.split("\t")).filter(p => (p[0] === "repo" || p[0] === "flatpak") && p[4])
            .map(p => ({ n: p[4], d: p[5] ?? "", src: p[0], id: p[1], c: p[3], icon: p[6] || p[1], fh: p[7] || "", extra: true })) }
    }
    // ── Packs: varias apps marcadas se instalan de una vez. «Desde Windows» usa las mismas marcas ──
    property var packs: []                   // [{ key, t, ids }], filas «coleccion» de la lista curada
    property string pack: "gaming"
    readonly property var packApps: {
        const p = packs.find(x => x.key === pack)
        return !p ? [] : p.ids.map(id => catalog.find(a => a.id === id || (a.alt ?? []).indexOf(id) >= 0 || (a.other && a.other.id === id))).filter(a => a)
    }
    readonly property bool picking: (cat === "packs" || cat === "windows") && query.trim().length <= 1
    property var marked: ({})                // id → marcada
    property var versions: ({})              // id → origen elegido en la tarjeta (Nativa o Flatpak)
    readonly property var pickable: !picking || !installedReady ? [] : shown.filter(a => !isInstalled(a) && !taken(a, StoreTask.busyId, StoreTask.queue))
    readonly property var chosen: pickable.filter(a => marked[a.id])
    function taken(a) { return [a.id].concat(a.other ? [a.other.id] : []).some(i => StoreTask.isBusy(i) || StoreTask.isQueued(i)) }
    function mark(id) { const m = Object.assign({}, marked); m[id] = !m[id]; marked = m }
    function markAll(on) { const m = Object.assign({}, marked); for (const a of pickable) m[a.id] = on; marked = m }
    function version(a) { return a.other && versions[a.id] === a.other.src ? Object.assign({}, a, { src: a.other.src, id: a.other.id }) : a }
    function installChosen(anyway) {
        if (!chosen.length) return
        if (SystemStatus.metered && !anyway) {
            Notifs.toast("Conexión de uso medido", "Instalar varias apps puede consumir muchos datos", "network-cellular-symbolic",
                         { actions: [{ t: "Descargar igual", a: () => win.installChosen(true) }] })
            return
        }
        const l = chosen.map(version)
        marked = ({}); StoreTask.startMany(l)
    }
    // logos de Flathub ya descargados por flatpak (si no están, se piden a la web de Flathub)
    property bool localLogos: false
    Process { id: logosDir; running: true; command: ["test", "-d", "/var/lib/flatpak/appstream/flathub/x86_64/active/icons/128x128"]; onExited: code => win.localLogos = code === 0 }
    function flathubId(a) { return a.fh || (a.src === "flatpak" ? a.id : a.other && a.other.src === "flatpak" ? a.other.id : "") }

    readonly property var base: [
        { n: "Discord", d: "Chat de voz y texto", src: "flatpak", id: "com.discordapp.Discord", alt: ["discord"], c: "internet", icon: "discord", featured: true, other: { src: "repo", id: "discord" } },
        { n: "Flatseal", d: "Permisos de Flatpak", src: "flatpak", id: "com.github.tchx84.Flatseal", alt: ["flatseal"], c: "sistema", icon: "com.github.tchx84.Flatseal", featured: true, other: { src: "repo", id: "flatseal" } },
        { n: "Spotify", d: "Música en streaming", src: "flatpak", id: "com.spotify.Client", alt: ["spotify", "spotify-launcher"], c: "multimedia", icon: "spotify", featured: true, other: { src: "repo", id: "spotify-launcher" } },
        { n: "Heroic", d: "Lanzador Epic / GOG", src: "flatpak", id: "com.heroicgameslauncher.hgl", alt: ["heroic-games-launcher-bin", "heroic-games-launcher"], c: "juegos", icon: "com.heroicgameslauncher.hgl" },
        { n: "Lutris", d: "Juegos y launchers", src: "repo", id: "lutris", c: "juegos", icon: "lutris", other: { src: "flatpak", id: "net.lutris.Lutris" } },
        { n: "Steam", d: "Plataforma de juegos", src: "repo", id: "steam", c: "juegos", icon: "steam", other: { src: "flatpak", id: "com.valvesoftware.Steam" } },
        { n: "Bottles", d: "Apps de Windows", src: "flatpak", id: "com.usebottles.bottles", alt: ["bottles"], c: "juegos", icon: "com.usebottles.bottles" },
        { n: "GIMP", d: "Editor de imágenes", src: "flatpak", id: "org.gimp.GIMP", alt: ["gimp"], c: "multimedia", icon: "gimp", other: { src: "repo", id: "gimp" } },
        { n: "LibreOffice", d: "Suite de ofimática", src: "repo", id: "libreoffice-fresh", alt: ["libreoffice-still"], c: "trabajo", icon: "libreoffice-main", other: { src: "flatpak", id: "org.libreoffice.LibreOffice" } },
        { n: "OBS Studio", d: "Grabación y streaming", src: "flatpak", id: "com.obsproject.Studio", alt: ["obs-studio"], c: "multimedia", icon: "com.obsproject.Studio", other: { src: "repo", id: "obs-studio" } },
        { n: "VS Code", d: "Editor de código", src: "repo", id: "code", alt: ["visual-studio-code-bin", "vscodium-bin"], c: "trabajo", icon: "code", other: { src: "flatpak", id: "com.visualstudio.code" } },
        { n: "Rhythmbox", d: "Reproductor de música", src: "repo", id: "rhythmbox", c: "multimedia", icon: "rhythmbox", other: { src: "flatpak", id: "org.gnome.Rhythmbox3" } },
        { n: "Firefox", d: "Navegador web", src: "repo", id: "firefox", c: "internet", icon: "firefox", other: { src: "flatpak", id: "org.mozilla.firefox" } },
        { n: "Thunderbird", d: "Correo electrónico", src: "repo", id: "thunderbird", c: "internet", icon: "thunderbird", other: { src: "flatpak", id: "org.mozilla.Thunderbird" } },
        { n: "VLC", d: "Reproductor de video", src: "repo", id: "vlc", c: "multimedia", icon: "vlc", other: { src: "flatpak", id: "org.videolan.VLC" } },
        { n: "Obsidian", d: "Notas en Markdown", src: "flatpak", id: "md.obsidian.Obsidian", alt: ["obsidian"], c: "trabajo", icon: "md.obsidian.Obsidian" },
        { n: "GNOME Disks", d: "Discos y particiones", src: "repo", id: "gnome-disk-utility", c: "sistema", icon: "org.gnome.DiskUtility" },
        { n: "Mission Center", d: "Monitor del sistema", src: "flatpak", id: "io.missioncenter.MissionCenter", alt: ["mission-center"], c: "sistema", icon: "io.missioncenter.MissionCenter", other: { src: "repo", id: "mission-center" } }
    ]

    readonly property var shown: {
        if (cat === "actualizaciones" && query.trim().length <= 1) return updates
        if (cat === "packs" && query.trim().length <= 1) return source === "todos" ? packApps : packApps.map(a => sided(a)).filter(a => a)
        if (cat === "windows" && query.trim().length <= 1) return source === "todos" ? fromWindows : fromWindows.map(a => sided(a)).filter(a => a)
        let l = query.trim().length > 1 ? results : cat === "inicio" ? base.filter(a => !a.featured) : catalog
        // también lo instalado que no está en el catálogo: sin esto no se podía quitar desde aquí
        // con algo escrito manda la búsqueda: en «Instaladas» el buscador no hacía nada
        const mineOnly = cat === "instaladas" && query.trim().length <= 1
        if (mineOnly) { l = catalog.filter(a => isInstalled(a)); const seen = {}; l.forEach(a => { seen[installedAs(a).id] = true }); l = l.concat(others.filter(a => !seen[a.id])) }
        else if (cat !== "inicio" && query.trim().length <= 1) l = l.filter(a => a.c === cat)
        if (source !== "todos") l = mineOnly ? l.filter(a => (installedAs(a) ?? a).src === source) : l.map(a => sided(a)).filter(a => a)
        return l
    }

    // con el filtro puesto, una app que está en los dos sitios se muestra en la versión pedida (antes desaparecía)
    function sided(a) {
        if (a.src === source) return a
        if (!a.other || a.other.src !== source) return null
        return Object.assign({}, a, { src: a.other.src, id: a.other.id, other: { src: a.src, id: a.id } })
    }
    property var others: []                  // instaladas por la persona y con ventana, de cualquier origen
    // instalada si está su id o alguno de sus paquetes alternativos (p. ej. Heroic del repo en vez de Flathub)
    // también cuenta la versión del otro gestor (Steam nativo o de Flathub: es la misma app) y, para los
    // resultados de búsqueda, el mismo nombre en el otro gestor (com.valvesoftware.Steam ↔ steam)
    function isInstalled(a) { return !!installedAs(a) }
    // el paquete que está de verdad: { src, id } o null. Quitar y abrir usan este, no el de la ficha (Heroic viene
    // del repositorio como heroic-games-launcher-bin, y «Quitar» buscaba el de Flathub, que no estaba)
    function installedAs(a) {
        for (const x of [a.id].concat(a.alt ?? [], a.other ? [a.other.id] : [])) if (installed[x]) return { src: installed[x], id: x }
        return a.other ? null : installedNames[shortName(a)] ?? null
    }
    function shortName(a) { return (a.src === "flatpak" ? a.id.split(".").pop() : a.id).toLowerCase() }
    // con qué gestor está instalada ("Repo", "Flatpak" o "")
    function installedFrom(a) { const r = installedAs(a); return !r ? "" : r.src === "repo" ? "Nativa" : "Flatpak" }
    property var installedNames: ({})        // nombre corto → { src, id }
    // una instalación o desinstalación a la vez; al terminar se vuelve a leer qué está instalado (sin sondeo)
    // sin base de paquetes descargada (live o recién instalado), la tienda busca en una copia propia
    // del usuario (fakeroot, como checkupdates): buscar no pide contraseña ni actualiza el sistema a medias
    readonly property string dbSh: 'db=/var/lib/pacman; u="${XDG_CACHE_HOME:-$HOME/.cache}/anura-store/db"; if [ ! -s /var/lib/pacman/sync/core.db ] || [ ! -s /var/lib/pacman/sync/extra.db ] || [ "$u/sync/extra.db" -nt /var/lib/pacman/sync/extra.db ]; then db="$u"; mkdir -p "$db"; ln -sfn /var/lib/pacman/local "$db/local"; flock "$db/../lock" sh -c "[ -s \\"\\$1/sync/extra.db\\" ] || { rm -f \\"\\$1/db.lck\\"; fakeroot -- pacman -Sy --dbpath \\"\\$1\\" --logfile /dev/null >/dev/null 2>&1; }" sh "$db"; fi; '
    // la tarea vive en StoreTask: sigue aunque se cierre la Tienda
    readonly property string busyId: StoreTask.busyId
    readonly property string busyVerb: StoreTask.busyVerb
    Connections { target: StoreTask; function onFinished() { win.refresh() } }
    // sin terminal: el avance se ve en el botón (services/StoreTask.qml); los paquetes del repositorio piden la
    // contraseña con el cuadro del sistema
    function run(a, verb) {
        const act = verb === "Quitar" ? "desinstalar" : "instalar"
        const t = verb === "Quitar" ? installedAs(a) ?? a : a
        StoreTask.start(a.id, verb === "Quitar" ? "La desinstalación" : "La instalación", a.n,
                        (t.src === "flatpak" ? [] : ["pkexec"]).concat(["/usr/bin/ribbit", "tienda", act, t.src, t.id, "--progreso"]))
    }
    function updateOne(a) {
        if (a.src === "repo") { Updates.updateAll(); return }      // un paquete suelto dejaría el sistema a medias
        StoreTask.start(a.id, "La actualización", a.n, ["flatpak", "update", "-y", a.id])
    }
    function install(a, anyway) {
        if (SystemStatus.metered && !anyway) {
            Notifs.toast("Conexión de uso medido", "Instalar " + a.n + " puede gastar bastantes datos", "network-cellular-symbolic",
                         { actions: [{ t: "Descargar igual", a: () => win.install(a, true) }] })
            return
        }
        run(a, "Instalar")
    }
    function uninstall(a) { run(a, "Quitar") }
    function launch(a) {
        const e = DesktopEntries.heuristicLookup(a.icon) ?? DesktopEntries.heuristicLookup(a.id) ?? DesktopEntries.heuristicLookup(a.n)
        const t = installedAs(a) ?? a
        if (e) AppProc.launch(e)
        else if (t.src === "flatpak") Quickshell.execDetached(["flatpak", "run", t.id])
        // recién instalada o con un .desktop de otro nombre (mousepad → org.xfce.mousepad): se busca el lanzador
        // cuyo Exec es el programa y se abre con gio, sin terminal. Solo los programas de consola van a kitty.
        else Quickshell.execDetached(["sh", "-c", 'for d in "$HOME/.local/share/applications" /usr/share/applications /var/lib/flatpak/exports/share/applications; do for f in "$d"/*.desktop; do [ -f "$f" ] || continue; grep -qi "^NoDisplay=true" "$f" && continue; e=$(grep -m1 "^Exec=" "$f"); case "$e" in "Exec=$1"|"Exec=$1 %"*|"Exec=/usr/bin/$1"|"Exec=/usr/bin/$1 %"*) exec gio launch "$f" ;; esac; done; done; command -v "$1" >/dev/null && exec kitty --hold "$1"; notify-send -a AnuraOS "No encontré «$1»" "Está disponible en el menú Inicio."', "abrir", t.id])
    }

    Process {
        id: inst
        command: ["sh", "-c", "pacman -Qq 2>/dev/null | sed 's/^/R /'; flatpak list --app --columns=application 2>/dev/null | sort -u | sed 's/^/F /'"]
        stdout: StdioCollector { onStreamFinished: {
            const o = {}, n = {}
            text.split("\n").forEach(l => {
                const p = l.trim().split(" "); if (p.length < 2) return
                const src = p[0] === "F" ? "flatpak" : "repo"
                o[p[1]] = src
                const k = (p[0] === "F" ? p[1].split(".").pop() : p[1]).toLowerCase()
                if (!n[k]) n[k] = { src: src, id: p[1] }
            })
            win.installed = o; win.installedNames = n
        } }
        onExited: { win.installedReady = true; if (!extras.running) extras.running = true }
    }
    // nombre e ícono de lo instalado: Flatpak los trae; los del repositorio salen de su lanzador
    Process {
        id: extras
        command: ["python3", Qt.resolvedUrl("../../services/instaladas.py").toString().replace(/^file:\/\//, "")]
        stdout: StdioCollector { onStreamFinished: { try { win.others = JSON.parse(text) } catch (e) { win.others = [] } } }
    }
    Process {
        id: count
        command: ["sh", "-c", win.dbSh + "a=$(pacman --dbpath \"$db\" -Slq 2>/dev/null | wc -l); b=$(flatpak remote-ls " + (SystemStatus.metered ? "--cached " : "") + "--system --app flathub 2>/dev/null | wc -l); echo $((a+b))"]
        stdout: StdioCollector { onStreamFinished: { win.total = parseInt(text.trim()) || 0; if (win.query.trim().length > 1) debounce.restart() } }  // con la lista ya bajada, repetir la búsqueda
    }
    // catálogo al día sin pedirlo: si las listas tienen más de `mins` minutos (o no están), se bajan en segundo plano.
    // Las de pacman van a la copia propia: leer las del sistema sin actualizarlo lo dejaría a medias
    function updateCatalog(mins) { if (!catalogUp.running && !SystemStatus.metered) { catalogUp.mins = mins; catalogUp.running = true } }
    Process {
        id: catalogUp
        property int mins: 1440
        command: ["sh", "-c", 'viejo() { [ ! -s "$1" ] || [ "$2" = 0 ] || [ -n "$(find -L "$1" -mmin +"$2" 2>/dev/null)" ]; }; '
            + 'db="${XDG_CACHE_HOME:-$HOME/.cache}/anura-store/db"; n=1; '
            + 'if viejo "$db/sync/extra.db" "$1" && viejo /var/lib/pacman/sync/extra.db "$1"; then mkdir -p "$db"; ln -sfn /var/lib/pacman/local "$db/local"; '
            + 'flock "$db/../lock" sh -c "rm -f \\"\\$1/db.lck\\"; exec fakeroot -- pacman -Sy --dbpath \\"\\$1\\" --logfile /dev/null" sh "$db" >/dev/null 2>&1 && { touch "$db/sync/extra.db"; n=0; }; fi; '
            + 'if viejo /var/lib/flatpak/appstream/flathub/x86_64/.timestamp "$1" || [ ! -e /var/lib/flatpak/appstream/flathub/x86_64/active ]; then flatpak update --system --appstream >/dev/null 2>&1 && n=0; fi; exit $n', "catalogo", String(catalogUp.mins)]
        onExited: code => { if (code === 0) { logosDir.running = true; count.running = true; Updates.check(); if (win.query.trim().length > 1) win.startSearch() } }
    }
    Process {
        id: search
        property string q: ""
        command: ["sh", "-c", win.dbSh + 'pacman --dbpath "$db" -Ss -- "$1" 2>/dev/null | paste - - | awk -v q="$(printf %s "$1" | tr "[:upper:]" "[:lower:]")" \'{ n = substr($1, index($1, "/") + 1); if (!s[n]++) print (n == q ? 0 : index(n, q) == 1 ? 1 : index(n, q) ? 2 : 3) "\\t" $0 }\' | sort -s -n -k1,1 | cut -f2- | head -30 | sed "s/^[^/]*\\/\\([^ ]*\\) [^\\t]*\\t */R\\t\\1\\t/"; flatpak search --system --columns=name,application,description -- "$1" 2>/dev/null | head -30 | sed "s/^/F\\t/"', "sh", search.q]
        stdout: StdioCollector {
            onStreamFinished: {
                if (search.q !== win.query.trim()) return       // ya se escribió otra cosa
                const found = text.split("\n").filter(l => l.length).map(l => {
                    const p = l.split("\t")
                    return p[0] === "F" ? { n: p[1], id: p[2], d: p[3] ?? "", src: "flatpak", icon: p[2], c: "" }
                                        : { n: p[1], id: p[1], d: (p[2] ?? "").trim(), src: "repo", icon: p[1], c: "" }
                }).filter(a => a.id)
                // un paquete del repositorio usa el logo de la misma app en Flathub (gimp ↔ org.gimp.GIMP)
                const logo = {}
                for (const a of found) if (a.src === "flatpak") { const k = win.shortName(a); if (!logo[k]) logo[k] = a.id }
                for (const a of found) if (a.src === "repo") a.fh = logo[a.id.toLowerCase()] ?? ""
                // primero las apps de Flathub: los repositorios traen también piezas sueltas para programadores.
                // Si el nombre es justo lo que se buscó, va arriba venga de donde venga
                const rank = a => win.plain(a.n) === win.plain(search.q) ? 0 : a.src === "flatpak" ? 1 : a.fh ? 2 : 3
                found.sort((a, b) => rank(a) - rank(b))
                const mine = win.matches(search.q)
                win.results = mine.concat(found.filter(r => !mine.some(m => m.id === r.id || (m.alt ?? []).indexOf(r.id) >= 0 || (m.other && m.other.id === r.id) || (r.src === "flatpak" && m.fh === r.id))))
            }
        }
        // si cambió lo escrito mientras buscaba, busca lo nuevo
        onExited: if (win.query.trim().length > 1 && win.query.trim() !== search.q) win.startSearch()
    }
    // lo del catálogo aparece al instante; pacman y Flathub completan la lista al terminar
    function plain(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "") }      // «musica» también encuentra «Música»
    function matches(q) { const w = WinWords.store(q.toLowerCase()), p = plain(q); return catalog.filter(a => w.indexOf(a.n) >= 0 || plain(a.n + "\n" + a.d + "\n" + a.id).indexOf(p) >= 0) }
    readonly property bool searching: search.running || debounce.running
    function startSearch() {
        debounce.stop()
        if (search.running || query.trim().length < 2) return   // al terminar la que corre se lanza la nueva
        search.q = query.trim(); search.running = true
    }
    Timer { id: debounce; interval: 350; onTriggered: win.startSearch() }
    onQueryChanged: { results = query.trim().length > 1 ? matches(query.trim()) : []; if (query.trim().length > 1) debounce.restart(); else debounce.stop() }
    property real reveal: 1
    NumberAnimation { id: reveal; target: win; property: "reveal"; from: 0; to: 1; duration: Motion.reveal }
    property bool _searched: false       // la primera visita de cada apertura busca a la vista; después, con el botón
    // cambio de categoría: crossfade + slide corto 6px (220ms, curva estándar)
    onCatChanged: { if (cat === "actualizaciones" && !_searched && !Updates.updating) { _searched = true; Updates.check(true) } grid.positionViewAtBeginning(); catIn.restart() }
    ParallelAnimation {
        id: catIn
        NumberAnimation { targets: [hero, secTitle, grid]; property: "opacity"; from: 0; to: 1; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
        NumberAnimation { target: gridShift; property: "y"; from: 6; to: 0; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
    }

    sidebar: Item {
        anchors.fill: parent
        Rectangle {
            id: sidePill
            property Item target: null
            property bool settled: false
            width: parent.width; height: 40; radius: Theme.radiusXs + 2; color: Theme.tonalContainer
            y: target ? target.y : 0
            visible: target !== null; opacity: win.query.trim().length > 1 ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            Behavior on y { enabled: sidePill.settled && !Motion.reduced; NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
            Timer { running: win.visible; interval: Motion.release; onTriggered: sidePill.settled = true }
        }
        Column {
            width: parent.width
            spacing: 2
            Repeater {
                model: [["inicio", "Inicio", "go-home-symbolic"], ["packs", "Packs", "view-grid-symbolic"], ["juegos", "Juegos", "input-gaming-symbolic"], ["internet", "Internet", "web-browser-symbolic"],
                        ["multimedia", "Multimedia", "applications-multimedia-symbolic"], ["trabajo", "Trabajo", "x-office-document-symbolic"],
                        ["sistema", "Sistema", "preferences-system-symbolic"], ["windows", "Desde Windows", "computer-symbolic"],
                        ["instaladas", "Instaladas", "emblem-ok-symbolic"], ["actualizaciones", "Actualizaciones", "software-update-available-symbolic"]]
                Rectangle {
                    required property var modelData
                    // al buscar se mira en todas: ninguna queda marcada
                    readonly property bool on: win.cat === modelData[0] && win.query.trim().length <= 1
                    readonly property bool mine: win.cat === modelData[0]
                    onMineChanged: if (mine) sidePill.target = this
                    Component.onCompleted: if (mine) sidePill.target = this
                    // «Desde Windows» solo aparece si hay una partición de Windows con apps que tengan equivalente
                    visible: modelData[0] !== "windows" || win.fromWindows.length > 0
                    width: parent.width; height: visible ? 40 : 0; radius: Theme.radiusXs + 2
                    color: on ? "transparent" : sm.containsMouse ? Theme.hoverTint : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: modelData[2]; size: 16; color: parent.on ? Theme.inkOnTonal : Theme.textSecondary }
                    Txt { anchors.verticalCenter: parent.verticalCenter; x: Theme.space3 + 16 + Theme.space3; width: parent.width - x - Theme.space3; text: modelData[1]; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: parent.on ? Font.DemiBold : Font.Normal; elide: Text.ElideRight }
                    // actualizaciones pendientes: un contador a la derecha
                    Rectangle {
                        visible: modelData[0] === "actualizaciones" && win.updates.length > 0
                        anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        width: Math.max(20, uc.implicitWidth + 10); height: 20; radius: 10
                        color: parent.on ? Qt.alpha(Theme.inkOnTonal, 0.16) : Theme.accentPurple
                        Txt { id: uc; anchors.centerIn: parent; width: implicitWidth; text: win.updates.length > 99 ? "99+" : win.updates.length; color: parent.parent.on ? Theme.inkOnTonal : "white"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold }
                    }
                    MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.cat = modelData[0]; win.query = ""; q.text = "" } }
                    KeyArea { name: modelData[1]; role: Accessible.PageTab; checked: parent.on; onActivated: { win.cat = modelData[0]; win.query = ""; q.text = "" } }
                }
            }
        }
        // lo que se está instalando o actualizando, a la vista desde cualquier categoría
        Column {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: Theme.space3
            Rectangle {
                visible: StoreTask.active && !(scene.here && Updates.updating)     // ahí ya lo muestra la escena
                width: parent.width; height: 92; radius: Theme.radiusMd
                color: Theme.cardFill
                Column {
                    anchors { fill: parent; margins: Theme.space3 }
                    spacing: Theme.space1
                    Txt { width: parent.width; text: StoreTask.busyId === "*" ? "Actualizando el sistema" : StoreTask.name + (StoreTask.waiting ? "  ·  " + StoreTask.waiting + " en cola" : ""); font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Txt { width: parent.width; text: StoreTask.phase + " · " + Math.round(StoreTask.progress * 100) + " %"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 } elide: Text.ElideRight }
                    TaskButton { width: parent.width; height: 28; radius: 14 }
                }
            }
            // el catálogo se pone al día solo; el botón es solo para forzarlo
            Item {
                width: parent.width; height: 32
                Txt { anchors { left: parent.left; leftMargin: Theme.space2; right: catBtn.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                      text: catalogUp.running || count.running ? "Actualizando el catálogo…" : "Catálogo al día"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                GlassButton { id: catBtn; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                              height: 32; themeIcon: "view-refresh-symbolic"; horizontalPadding: Theme.space3; opacity: catalogUp.running ? 0.5 : 1
                              onClicked: win.updateCatalog(0) }
            }
        }
    }

    // botón de la tarea en marcha: se llena de color según el avance y al pasar el puntero ofrece cancelar.
    // Dos pasos: el primer clic avisa y el segundo (dentro de 4 s) corta la descarga.
    component TaskButton: Rectangle {
        id: tb
        property bool ask: false
        color: Theme.isDark ? Theme.surfaceHigh : Theme.inkA(0.08)
        clip: true
        Rectangle {
            width: Math.max(parent.height, parent.width * StoreTask.progress); height: parent.height; radius: parent.radius
            color: tb.ask ? Theme.error : Theme.accentSolid
            Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
        Txt {
            id: tbT
            anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - Theme.space3); elide: Text.ElideRight
            readonly property bool over: tbH.hovered && StoreTask.cancelable
            text: tb.ask ? "¿Cancelar?" : over ? "Cancelar" : Math.round(StoreTask.progress * 100) + " %"
            color: Theme.isDark || StoreTask.progress > 0.55 ? "white" : Theme.textPrimary
            font.weight: Font.DemiBold; font.features: { "tnum": 1 }
        }
        Timer { running: tb.ask; interval: 4000; onTriggered: tb.ask = false }
        HoverHandler { id: tbH; cursorShape: StoreTask.cancelable ? Qt.PointingHandCursor : Qt.ArrowCursor }
        function tap() {
            if (!StoreTask.cancelable) return
            if (tb.ask) { tb.ask = false; StoreTask.cancel() } else tb.ask = true
        }
        TapHandler { onTapped: tb.tap() }
        KeyArea { enabled: StoreTask.cancelable; name: tb.ask ? "Confirmar la cancelación" : "Cancelar la descarga"; onActivated: tb.tap() }
    }

    component Chip: Rectangle {
        property string label
        property bool green
        width: cl.implicitWidth + Theme.space4; height: 22; radius: 11
        color: green ? Qt.alpha(Theme.success, 0.18) : Theme.isDark ? Theme.hoverTint : Theme.inkA(0.06)
        border.width: green ? 0 : 1; border.color: Theme.innerBorder
        Txt { id: cl; anchors.centerIn: parent; width: implicitWidth; text: parent.label; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; color: !parent.green ? Theme.textPrimary : Theme.isDark ? Qt.lighter(Theme.success, 1.5) : Qt.darker(Theme.success, 2) }
    }
    component AppIcon: Rectangle {
        property var app
        width: 52; height: 52; radius: Theme.radiusControl + 2
        readonly property string customIcon: app ? (IconIndex.override(app.icon) || IconIndex.override(app.id)) : ""
        // orden: override squircle Anura → ícono del tema → logo de Flathub en disco → web Flathub → genérico
        readonly property bool themed: customIcon !== "" || (!!app && Quickshell.iconPath(app.icon, true) !== "")
        readonly property string fid: app && !themed ? win.flathubId(app) : ""
        property int tries: win.localLogos ? 0 : 1
        onFidChanged: tries = win.localLogos ? 0 : 1
        color: customIcon !== "" ? "transparent" : (Theme.isDark ? Theme.pressTint : Theme.inkA(0.05))
        Icon { anchors.centerIn: parent; visible: logo.status !== Image.Ready; themeName: parent.customIcon !== "" ? (parent.app.icon || parent.app.id) : (parent.app ? parent.app.icon : ""); size: parent.customIcon !== "" ? parent.width : Math.round(parent.width * 0.77); opacity: parent.themed || logo.status !== Image.Loading ? 1 : 0.35 }
        Image {
            id: logo
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.77); height: width
            sourceSize: Qt.size(128, 128); mipmap: true; smooth: true; asynchronous: true
            source: parent.fid === "" || parent.tries > 1 ? "" : (parent.tries === 0 ? "file:///var/lib/flatpak/appstream/flathub/x86_64/active/icons/128x128/" : "https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/") + parent.fid + ".png"
            onStatusChanged: if (status === Image.Error) parent.tries++
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: Theme.space6 + Theme.space2
        anchors.topMargin: Theme.space4

        // buscador y filtros
        Row {
            id: top
            width: parent.width
            spacing: Theme.space3
            Rectangle {
                width: parent.width - filters.width - Theme.space3; height: Theme.hitSize; radius: Theme.radiusControl
                color: Theme.cardFill; border.width: q.activeFocus ? 2 : 1; border.color: q.activeFocus ? Theme.accent : Theme.border
                Icon {
                    id: si; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.textSecondary
                    // la lupa se mueve mientras busca
                    SequentialAnimation on rotation {
                        running: win.visible && win.searching && win.query.trim().length > 1; loops: Animation.Infinite; alwaysRunToEnd: true
                        NumberAnimation { to: 16; duration: Motion.nudge; easing.type: Easing.InOutSine }
                        NumberAnimation { to: -16; duration: Motion.fast; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: Motion.nudge; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: Motion.press }
                    }
                }
                // toda la caja recibe el clic, no solo la línea del texto
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: q.forceActiveFocus() }
                Item {
                    id: qx
                    anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    width: 32; height: 32; visible: q.text !== ""; z: 1
                    Rectangle { anchors.fill: parent; radius: 16; color: qxA.containsMouse ? Theme.hoverTint : "transparent" }
                    Icon { anchors.centerIn: parent; name: "close"; size: 12; color: Theme.textSecondary }
                    MouseArea { id: qxA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { q.text = ""; q.forceActiveFocus() } }
                    KeyArea { name: "Borrar la búsqueda"; radius: 16; onActivated: { q.text = ""; q.forceActiveFocus() } }
                }
                TextInput {
                    id: q
                    anchors { left: si.right; leftMargin: Theme.space3; right: qx.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    clip: true
                    color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 1
                    onTextChanged: win.query = text
                    activeFocusOnTab: true; Accessible.name: "Buscar aplicaciones"
                    // Enter busca sin esperar; Esc borra la búsqueda (con el campo vacío, cierra la tienda)
                    Keys.onReturnPressed: win.startSearch()
                    Keys.onEnterPressed: win.startSearch()
                    Keys.onEscapePressed: event => { if (text !== "") text = ""; else event.accepted = false }
                    Txt { anchors.fill: parent; visible: q.text === ""; elide: Text.ElideRight; text: win.total > 0 ? "Buscar entre " + win.total.toLocaleString(Qt.locale("es_CL"), "f", 0) + " apps" : "Buscar apps"; color: Theme.textSecondary; verticalAlignment: Text.AlignVCenter }
                }
            }
            // selector segmentado: una píldora se desliza hasta el filtro elegido
            Item {
              width: filters.width; height: filters.height
              Rectangle {
                readonly property Item target: srcRep.count === 3 ? srcRep.itemAt(["todos", "flatpak", "repo"].indexOf(win.source)) : null
                visible: !!target
                x: target ? target.x : 0
                width: target ? target.width : 0; height: 44; radius: 22
                color: Theme.tonalContainer
                Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
                Behavior on width { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.1 } }
              }
              Row {
                id: filters
                spacing: Theme.space2
                Repeater {
                    id: srcRep
                    model: [["todos", "Todos"], ["flatpak", "Flatpak"], ["repo", "Nativas"]]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: win.source === modelData[0]
                        width: fl.implicitWidth + 36; height: 44; radius: 22
                        color: on ? "transparent" : Theme.cardFill
                        border.width: on ? 0 : 1; border.color: Theme.innerBorder
                        Txt { id: fl; anchors.centerIn: parent; width: implicitWidth; text: modelData[1]; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.source = modelData[0] }
                        KeyArea { name: "Origen: " + modelData[1]; role: Accessible.RadioButton; checked: parent.on; onActivated: win.source = modelData[0] }
                    }
                }
              }
            }
        }

        // destacados
        Rectangle {
            id: hero
            visible: win.cat === "inicio" && win.query.trim().length <= 1
            y: top.height + Theme.space6
            width: parent.width; height: visible ? 176 : 0
            radius: Theme.radiusLg
            clip: true
            // de noche, el acento hundido en el cristal; de día, pleno. El texto blanco se lee en los dos
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.isDark ? Theme._mix("#141A26", Theme.accentPurple, 0.24) : Qt.darker(Theme.accentSolid, 1.55) }
                GradientStop { position: 1; color: Theme.isDark ? Theme._mix("#141A26", Theme.accentPurple, 0.62) : Theme.accentSolid }
            }
            readonly property var featured: win.base.filter(a => a.featured).concat(win.base.filter(a => ["steam", "com.obsproject.Studio", "libreoffice-fresh"].indexOf(a.id) >= 0))
            property int idx: 0
            readonly property var cur: featured[idx] ?? null
            function go(i) { if (i === idx) return; next = i; heroText.opacity = 0; heroSwap.restart() }
            property int next: 0
            HoverHandler { id: heroHover }
            // cada 7 s pasa a la siguiente (se detiene con el puntero encima)
            Timer { interval: 7000; repeat: true; running: hero.visible && win.visible && !heroHover.hovered && hero.featured.length > 1
                    onTriggered: hero.go((hero.idx + 1) % hero.featured.length) }
            Timer { id: heroSwap; interval: 180; onTriggered: { hero.idx = hero.next; heroText.opacity = 1 } }
            // la luz del banner sale del logo de la app: el mismo logo, chico, borroso y muy agrandado
            ClippingRectangle {
                anchors.fill: parent; radius: hero.radius; color: "transparent"
                visible: !Prefs.calm
                AppIcon {
                    app: hero.cur
                    width: 120; height: 120; radius: 0; color: "transparent"
                    x: heroIcon.x + heroIcon.width / 2 - width / 2; anchors.verticalCenter: parent.verticalCenter
                    scale: 4; opacity: heroText.opacity * 0.4
                    layer.enabled: true; layer.smooth: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 48; saturation: 0.3 }
                }
            }
            Item {
                id: heroText
                anchors.fill: parent
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                AppIcon {
                    id: heroIcon
                    app: hero.cur
                    x: Theme.space6 + Theme.space2; anchors.verticalCenter: parent.verticalCenter
                    width: 104; height: 104; radius: 26
                    scale: 0.86 + 0.14 * heroText.opacity       // crece un poco al llegar
                    color: Qt.alpha("white", 0.14)
                }
                Column {
                    anchors { left: heroIcon.right; leftMargin: Theme.space6; right: heroBtn.left; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Txt { width: parent.width; text: "Destacada"; color: Qt.alpha("white", 0.78); font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold }
                    Txt { width: parent.width; text: hero.cur ? hero.cur.n : ""; color: "white"; font.pixelSize: Theme.titleSize + 8; font.weight: Font.Bold; elide: Text.ElideRight }
                    Txt { width: parent.width; text: hero.cur ? hero.cur.d : ""; color: Qt.alpha("white", 0.86); font.pixelSize: Theme.bodySize + 1; elide: Text.ElideRight }
                }
                Rectangle {
                    id: heroBtn
                    readonly property bool isIn: !!hero.cur && win.isInstalled(hero.cur)
                    readonly property bool busy: !!hero.cur && win.busyId !== "" && StoreTask.isBusy(hero.cur.id)
                    readonly property bool queued: !!hero.cur && StoreTask.isQueued(hero.cur.id)
                    anchors { right: parent.right; rightMargin: Theme.space6 + Theme.space2; verticalCenter: parent.verticalCenter }
                    width: 132; height: 44; radius: 22
                    enabled: win.installedReady; opacity: enabled ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    color: hb.pressed ? Qt.darker("white", 1.12) : hb.containsMouse ? "white" : Qt.alpha("white", 0.92)
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: heroBtn.queued ? "En cola" : heroBtn.isIn ? "Abrir" : "Instalar"; color: Qt.darker(Theme.accentSolid, 1.35); font.weight: Font.DemiBold }
                    TaskButton { visible: heroBtn.busy; anchors.fill: parent; radius: parent.radius; color: Theme.isDark ? "#1B2433" : "#DCE6FA" }
                    MouseArea { id: hb; enabled: !heroBtn.busy; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: go()
                                function go() { if (heroBtn.queued) StoreTask.unqueue(hero.cur.id); else if (hero.cur && !heroBtn.busy) heroBtn.isIn ? win.launch(hero.cur) : win.install(hero.cur) } }
                    KeyArea { enabled: !heroBtn.busy; name: (heroBtn.queued ? "Quitar de la cola " : heroBtn.isIn ? "Abrir " : "Instalar ") + (hero.cur?.n ?? ""); onActivated: hb.go() }
                }
            }
            // puntos: en cuál va (clic para saltar)
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space3 }
                spacing: Theme.space2
                Repeater {
                    model: hero.featured.length
                    Rectangle {
                        required property int index
                        width: index === hero.idx ? 20 : 8; height: 8; radius: 4
                        color: Qt.alpha("white", index === hero.idx ? 1 : 0.35)
                        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        TapHandler { margin: 6; onTapped: hero.go(parent.index) }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }

        // packs: qué lista se está viendo
        Flow {
            id: packBar
            visible: win.cat === "packs" && win.query.trim().length <= 1
            y: top.height + Theme.space6
            width: parent.width; height: visible ? implicitHeight : 0
            spacing: Theme.space2
            Repeater {
                model: win.packs
                Rectangle {
                    required property var modelData
                    readonly property bool on: win.pack === modelData.key
                    function go() { win.pack = modelData.key; win.marked = ({}); grid.positionViewAtBeginning(); catIn.restart() }
                    width: pkL.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
                    color: on ? Theme.tonalContainer : pkA.containsMouse ? Qt.tint(Theme.cardFill, Theme.hoverTint) : Theme.cardFill
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Txt { id: pkL; anchors.centerIn: parent; width: implicitWidth; text: modelData.t; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: Font.DemiBold }
                    MouseArea { id: pkA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.go() }
                    KeyArea { name: "Pack " + modelData.t; role: Accessible.RadioButton; checked: parent.on; onActivated: parent.go() }
                }
            }
        }
        // marcar e instalar de una vez
        Row {
            visible: win.picking && grid.count > 0
            anchors { right: parent.right; verticalCenter: secTitle.verticalCenter }
            spacing: Theme.space2
            GlassButton { height: 40; visible: win.pickable.length > 0; text: win.chosen.length === win.pickable.length ? "Quitar marcas" : "Marcar todas"; onClicked: win.markAll(win.chosen.length !== win.pickable.length) }
            GlassButton { height: 40; primary: true; visible: win.chosen.length > 0; themeIcon: "folder-download-symbolic"
                          text: win.chosen.length === 1 ? "Instalar 1 app" : "Instalar " + win.chosen.length + " apps"; onClicked: win.installChosen() }
        }

        // título de la sección sobre la grilla
        Txt {
            id: secTitle
            y: hero.y + hero.height + packBar.height + (scene.here ? Theme.space3 : Theme.space6)
            visible: !scene.here || scene.landed
            width: parent.width
            text: win.query.trim().length > 1 ? "Resultados" : ({ inicio: "Populares", juegos: "Juegos", internet: "Internet", multimedia: "Multimedia", trabajo: "Trabajo",
                    sistema: "Sistema", packs: (win.packs.find(p => p.key === win.pack) ?? {}).t ?? "Packs", windows: "Apps que usabas en Windows", instaladas: "Instaladas", actualizaciones: win.updates.length === 1 ? "1 actualización" : win.updates.length + " actualizaciones" })[win.cat] || ""
            // cuántas hay en la sección, en gris junto al título
            Txt {
                x: parent.contentWidth + Theme.space2
                anchors.baseline: parent.baseline
                width: implicitWidth
                visible: grid.count > 0 && win.cat !== "inicio" && !scene.here || (grid.count > 0 && win.query.trim().length > 1)
                text: grid.count
                color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 1
            }
            font.pixelSize: Theme.bodySize + 4; font.weight: Font.Bold
            elide: Text.ElideRight
        }
        // en Actualizaciones, la escena ocupa todo el recuadro hasta que los logos vuelan a la lista
        UpdateStage {
            id: scene
            readonly property bool here: win.cat === "actualizaciones" && win.query.trim().length < 2
            visible: here && land < 1
            z: 2
            y: top.height + Theme.space6; width: parent.width; height: parent.height - y
            shown: win.visible
            landing: i => Qt.point(i % grid.cols * grid.cellWidth + Theme.space4, grid.y - scene.y + Math.floor(i / grid.cols) * grid.cellHeight + Theme.space4)
            onLandedChanged: if (landed && here) reveal.restart()
        }
        Row {
            visible: scene.here && scene.landed
            anchors { right: parent.right; verticalCenter: secTitle.verticalCenter }
            spacing: Theme.space2
            opacity: win.reveal
            GlassButton { height: 40; themeIcon: "view-refresh-symbolic"; text: "Buscar de nuevo"; onClicked: Updates.check(true) }
            GlassButton { height: 40; primary: true; themeIcon: "folder-download-symbolic"; text: "Actualizar todo"; onClicked: Updates.updateAll() }
        }
        // skeleton de carga mientras se lee lo instalado o se busca sin resultados previos
        Grid {
            id: loadGrid
            visible: (!win.installedReady || (win.searching && win.shown.length === 0)) && !scene.here
            y: secTitle.y + secTitle.height + Theme.space3
            width: parent.width + Theme.space6
            columns: grid.cols
            Repeater {
                model: grid.cols * 2
                Item {
                    width: grid.cellWidth; height: 152
                    Rectangle {
                        anchors.fill: parent; anchors.rightMargin: Theme.space6; anchors.bottomMargin: Theme.space6
                        radius: Theme.radiusCard; color: Theme.cardFill
                        Skeleton { x: Theme.space4; y: Theme.space4; width: 52; height: 52; radius: Theme.radiusControl + 2 }
                        Skeleton { x: Theme.space4 + 64; y: Theme.space4 + 4; width: parent.width - 112; height: 16 }
                        Skeleton { x: Theme.space4 + 64; y: Theme.space4 + 28; width: parent.width - 148; height: 12 }
                        Skeleton { anchors { right: parent.right; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space3 } width: 112; height: Theme.hitSize; radius: Theme.radiusControl }
                    }
                }
            }
        }
        // grilla
        GridView {
            id: grid
            transform: Translate { id: gridShift }
            y: secTitle.y + secTitle.height + (scene.here || win.picking ? Theme.space6 : Theme.space3)
            visible: (!scene.here || scene.landed) && !loadGrid.visible
            // cada celda trae su separación a la derecha: con ese margen de más, la última tarjeta termina donde el banner
            width: parent.width + Theme.space6; height: parent.height - y
            // en pantallas chicas, menos columnas: con tres, los botones se encimaban con las etiquetas
            readonly property int cols: Math.max(1, Math.min(3, Math.floor(width / 380)))
            cellWidth: width / cols; cellHeight: 152
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.shown
            reuseItems: true
            delegate: Item {
                required property var modelData
                required property int index
                // la lista de actualizaciones entra en cascada, detrás de los logos que vuelan hacia ella
                readonly property real inK: scene.here ? stagger(win.reveal, Math.min(index, 11)) : 1
                function stagger(v, i) { const x = Math.max(0, Math.min(1, v * 2 - i * 0.09)); return 1 - Math.pow(1 - x, 3) }
                opacity: inK
                // tarjeta reciclada para otra app: vuelve a su origen de fábrica (Nativa o Flatpak)
                onModelDataChanged: pick = win.versions[modelData.id] || modelData.src
                width: grid.cellWidth; height: grid.cellHeight
                readonly property bool isIn: win.isInstalled(modelData) && !modelData.update
                readonly property bool busy: win.busyId !== "" && (StoreTask.isBusy(modelData.id) || !!modelData.other && StoreTask.isBusy(modelData.other.id))
                readonly property string queued: StoreTask.isQueued(modelData.id) ? modelData.id : modelData.other && StoreTask.isQueued(modelData.other.id) ? modelData.other.id : ""
                // las apps que existen nativas y en Flathub dejan elegir antes de instalar
                property string pick: win.versions[modelData.id] || modelData.src
                onPickChanged: if (modelData.other && (win.versions[modelData.id] || modelData.src) !== pick) win.versions[modelData.id] = pick
                readonly property bool canPick: win.picking && win.installedReady && !isIn && !busy && queued === ""
                readonly property bool marked: canPick && !!win.marked[modelData.id]
                readonly property var chosen: !modelData.other || pick === modelData.src ? modelData
                    : Object.assign({}, modelData, { src: modelData.other.src, id: modelData.other.id, alt: [] })
                Rectangle {
                    anchors.fill: parent; anchors.rightMargin: Theme.space6; anchors.bottomMargin: Theme.space6
                    radius: Theme.radiusLg
                    transform: Translate { y: (1 - inK) * 28 }
                    color: ch.hovered ? Qt.tint(Theme.cardFill, Theme.hoverTint) : Theme.cardFill
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    border.width: marked ? 2 : 1; border.color: marked ? Theme.accentPurple : "transparent"
                    Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                    HoverHandler { id: ch }
                    AppIcon { id: ic; app: modelData; scale: ch.hovered && !Prefs.calm ? 1.06 : 1; Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } } opacity: scene.here && scene.land < 1 && index < scene.inRow ? 0 : 1; x: Theme.space4; y: Theme.space4 }
                    // toda la parte de arriba marca, no solo el círculo
                    MouseArea { visible: canPick; width: parent.width; height: ic.y + ic.height; cursorShape: Qt.PointingHandCursor; onClicked: win.mark(modelData.id) }
                    Rectangle {
                        id: tick
                        visible: canPick
                        anchors { right: parent.right; rightMargin: Theme.space4; top: parent.top; topMargin: Theme.space4 }
                        width: 24; height: 24; radius: 12
                        color: marked ? Theme.accentSolid : "transparent"
                        border.width: marked ? 0 : 2; border.color: Qt.alpha(Theme.textSecondary, 0.6)
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Icon { anchors.centerIn: parent; visible: marked; themeName: "object-select-symbolic"; size: 14; color: "white" }
                        KeyArea { name: "Marcar " + modelData.n; role: Accessible.CheckBox; checked: marked; onActivated: win.mark(modelData.id) }
                    }
                    Column {
                        anchors { left: ic.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4 + (tick.visible ? tick.width + Theme.space2 : 0); top: ic.top }
                        Txt { width: parent.width; text: modelData.n; font.weight: Font.Bold; font.pixelSize: Theme.bodySize + 3; elide: Text.ElideRight }
                        // mientras se instala, en qué va; con «¿Cancelar?» a la vista, qué pasa si se acepta
                        Txt { width: parent.width; color: cardTask.ask ? (Theme.isDark ? Qt.lighter(Theme.error, 1.35) : Theme.error) : Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; font.features: { "tnum": 1 }
                              text: cardTask.ask ? "Se cancelará la descarga. ¿Quieres continuar?" : cardTask.visible ? StoreTask.phase + "…" : mainBtn.parent.parent.queued ? "En espera" : modelData.d }
                    }
                    Row {
                        anchors { left: ic.right; leftMargin: Theme.space3; bottom: parent.bottom; bottomMargin: Theme.space4 }
                        spacing: Theme.space2
                        enabled: win.installedReady; opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        Chip { visible: !parent.parent.parent.isIn && !modelData.other; label: modelData.src === "flatpak" ? "Flatpak" : "Nativa" }
                        // con dos versiones: elegir cuál instalar (la marcada es la que se instala)
                        Repeater {
                            model: !parent.parent.parent.isIn && modelData.other ? [modelData.src, modelData.other.src] : []
                            Rectangle {
                                id: pk
                                required property string modelData
                                readonly property var card: parent.parent.parent
                                height: 22; radius: 11; width: pkT.implicitWidth + Theme.space3 * 2
                                color: card.pick === modelData ? Theme.tonalContainer : "transparent"
                                border.width: 1; border.color: "transparent"
                                Txt { id: pkT; anchors.centerIn: parent; width: implicitWidth; text: pk.modelData === "flatpak" ? "Flatpak" : "Nativa"; font.pixelSize: Theme.labelSize; verticalAlignment: Text.AlignVCenter }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: pk.card.pick = pk.modelData }
                                KeyArea { name: pkT.text; role: Accessible.RadioButton; checked: pk.card.pick === pk.modelData; onActivated: pk.card.pick = pk.modelData }
                            }
                        }
                        Chip { visible: parent.parent.parent.isIn && grid.cellWidth >= 432; green: true; label: "Instalada · " + (win.installedFrom(modelData) || "Nativa") }
                    }
                    GlassButton {
                        id: mainBtn
                        anchors { right: parent.right; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space3 }
                        width: 112; height: Theme.hitSize; radius: Theme.radiusControl; onCard: true
                        enabled: win.installedReady; opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        accent: !parent.parent.isIn
                        TaskButton { id: cardTask; visible: mainBtn.parent.parent.busy; anchors.fill: parent; radius: mainBtn.radius; onVisibleChanged: ask = false }
                        text: parent.parent.busy ? "" : parent.parent.queued ? "En cola  ×" : modelData.update ? "Actualizar" : parent.parent.isIn ? "Abrir" : "Instalar"
                        onClicked: if (parent.parent.queued) StoreTask.unqueue(parent.parent.queued); else if (!parent.parent.busy) modelData.update ? win.updateOne(modelData) : parent.parent.isIn ? win.launch(modelData) : win.install(parent.parent.chosen)
                        // al terminar, el botón da un pequeño salto al pasar a «Abrir»
                        property bool wasBusy: false
                        Connections {
                            target: mainBtn.parent.parent
                            function onBusyChanged() { if (!mainBtn.parent.parent.busy && mainBtn.wasBusy) done.restart(); mainBtn.wasBusy = mainBtn.parent.parent.busy }
                        }
                        SequentialAnimation {
                            id: done
                            NumberAnimation { target: mainBtn; property: "scale"; to: 1.08; duration: Motion.press; easing.type: Easing.OutQuad }
                            NumberAnimation { target: mainBtn; property: "scale"; to: 1; duration: Motion.release; easing.type: Easing.OutBack }
                        }
                    }
                    // quitar una app instalada desde la tienda
                    // «Quitar» discreto: solo texto, rojo al pasar el puntero
                    // dos pasos, como vaciar la papelera: el primer clic pide «¿Quitar?» (rojo) y el segundo quita;
                    // si no se confirma en 4 s, vuelve a «Quitar»
                    Txt {
                        id: quitBtn
                        property bool confirm: false
                        visible: parent.parent.isIn && !parent.parent.busy && !parent.parent.queued
                        anchors { right: mainBtn.left; rightMargin: Theme.space4; verticalCenter: mainBtn.verticalCenter }
                        width: implicitWidth
                        text: confirm ? "¿Quitar?" : "Quitar"
                        color: confirm || qh.hovered ? Theme.error : Theme.textSecondary
                        font.pixelSize: Theme.labelSize + 1; font.weight: confirm ? Font.DemiBold : Font.Medium
                        scale: confirm ? 1.06 : 1
                        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        onVisibleChanged: if (!visible) confirm = false
                        Timer { running: quitBtn.confirm; interval: 4000; onTriggered: quitBtn.confirm = false }
                        HoverHandler { id: qh; cursorShape: Qt.PointingHandCursor }
                        // quita la versión que está instalada (la nativa o la de Flathub)
                        function tap() {
                            if (!confirm) { confirm = true; return }
                            confirm = false
                            win.uninstall(parent.parent.modelData)
                        }
                        TapHandler { onTapped: quitBtn.tap() }
                        KeyArea { radius: 6; name: (quitBtn.confirm ? "Confirmar: quitar " : "Quitar ") + quitBtn.parent.parent.modelData.n; onActivated: quitBtn.tap() }
                    }
                }
            }
        }
        ScrollThumb { flick: grid; anchors { right: parent.right; rightMargin: -Theme.space6 } }
        // mientras busca: el hueco de las tarjetas que vienen, no una pantalla vacía
        Grid {
            id: ghosts
            visible: grid.count === 0 && !scene.here && win.query.trim().length > 1 && win.searching
            x: grid.x; y: grid.y; columns: grid.cols
            SequentialAnimation on opacity {
                running: ghosts.visible && win.visible && !Prefs.calm; loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.45; duration: Motion.pulse; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.45; to: 1; duration: Motion.pulse; easing.type: Easing.InOutSine }
            }
            Repeater {
                model: grid.cols * Math.max(1, Math.floor(grid.height / grid.cellHeight))
                Item {
                    width: grid.cellWidth; height: grid.cellHeight
                    Rectangle {
                        anchors { fill: parent; rightMargin: Theme.space6; bottomMargin: Theme.space6 }
                        radius: Theme.radiusLg; color: Theme.cardFill
                        Rectangle { x: Theme.space4; y: Theme.space4; width: 52; height: 52; radius: 14; color: Theme.hoverTint }
                        Rectangle { x: 80; y: 20; width: parent.width * 0.38; height: 14; radius: 7; color: Theme.hoverTint }
                        Rectangle { x: 80; y: 44; width: parent.width * 0.56; height: 10; radius: 5; color: Theme.hoverTint }
                        Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space4 } width: 110; height: 32; radius: Theme.radiusXs + 2; color: Theme.hoverTint }
                    }
                }
            }
        }
        // estado vacío: ícono, mensaje y, si era una búsqueda, un botón para limpiarla
        Column {
            visible: grid.count === 0 && !scene.here && !ghosts.visible     // ahí ya lo dice la escena
            anchors.centerIn: grid
            spacing: Theme.space3
            readonly property bool noHits: win.query.trim().length > 1 && !win.searching
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64; height: 64; radius: 32
                color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                Icon { anchors.centerIn: parent; size: 28; visible: !parent.parent.noHits
                       themeName: "system-search-symbolic" }
                // sin resultados: el símbolo de AnuraOS en vez de una lupa
                AnuraLogo { anchors.centerIn: parent; visible: parent.parent.noHits; size: 36; opacity: 0.85 }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, grid.width - Theme.space6 * 2); elide: Text.ElideRight
                text: win.query.trim().length > 1 && win.searching ? "Buscando…" : count.running ? "Descargando el catálogo de apps…" : win.query.trim().length > 1 ? "Sin resultados para «" + win.query.trim() + "»" : "No hay apps para mostrar"
                font.pixelSize: Theme.bodySize + 2; font.weight: Font.Medium
            }
            Txt {
                visible: parent.noHits
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth
                text: "Comprueba la ortografía o prueba con otro nombre"
                color: Theme.textSecondary
            }
            GlassButton {
                visible: parent.noHits
                anchors.horizontalCenter: parent.horizontalCenter
                height: 36; themeIcon: "edit-clear-symbolic"; text: "Borrar búsqueda"
                onClicked: { win.query = ""; q.text = "" }
            }
        }
    }
}
