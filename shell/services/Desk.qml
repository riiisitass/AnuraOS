pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Estado del escritorio: widgets activos con su posición, tareas, notas y
// si la isla muestra el reloj. Se guarda en ~/.local/state/anura/desk.json.
Singleton {
    id: root

    // widget que se está diseñando en Personalizar › Widgets (lo fija el menú del widget)
    property string designTarget: "clock"
    // diseños del reloj, letras y fondos: [clave, nombre, muestra, peso, ícono]
    readonly property var clockStyles: [
        ["clasico", "Clásico", "<small>mié</small><br>12:00"], ["normal", "Normal", "12:00<br><small>mié</small>"],
        ["grande", "Grande", "<b>12:00</b>", Font.Bold], ["fino", "Fino", "12:00", Font.Thin], ["apilado", "Apilado", "12<br>00", Font.Black], ["texto", "Texto", "las<br><b>doce</b>", Font.Normal],
        ["cristal", "Cristal", "12:00", Font.Black],
        ["analogico", "Analógico", "", 0, "preferences-system-time-symbolic"], ["puntos", "Puntos", "", 0, "view-app-grid-symbolic"]]
    // color y borde de los números del reloj: [valor, nombre, muestra]
    readonly property var tones: [["", "Auto"], ["#FFFFFF", "Blanco", "#FFFFFF"], ["#11151E", "Negro", "#11151E"], ["#93C5FD", "Zafiro", "#93C5FD"], ["#67E8F9", "Cian", "#67E8F9"],
        ["#6EE7B7", "Verde", "#6EE7B7"], ["#FCD34D", "Ámbar", "#FCD34D"], ["#FCA5A5", "Coral", "#FCA5A5"], ["#F0ABFC", "Rosa", "#F0ABFC"]]
    readonly property var edges: [["", "No"], ["#11151E", "Negro", "#11151E"], ["#FFFFFF", "Blanco", "#FFFFFF"], ["#3B82F6", "Zafiro", "#3B82F6"], ["#F59E0B", "Ámbar", "#F59E0B"], ["#EF4444", "Rojo", "#EF4444"]]
    readonly property var fontChoices: [
        ["sistema", "Sistema", Theme.fontUi], ["redonda", "Redonda", Theme.fontRounded], ["geometrica", "Geométrica", Theme.fontGeometric],
        ["clasica", "Clásica", Theme.fontSerif], ["mono", "Código", Theme.fontMono], ["mano", "Manuscrita", Theme.fontHand]]
    readonly property var bgChoices: [["vidrio", "Vidrio"], ["color", "Color"], ["oscuro", "Oscuro"], ["sutil", "Sutil"], ["ninguno", "Ninguno"]]
    // «Color» (opcional): vidrio teñido con el color propio de cada widget, como los de iOS 26
    function hue(id) {
        if (id === "notes") return ({ morado: Theme.accentPurple, cian: Theme.accentCyan })[opt("notes", "color", "amarillo")] ?? Theme.warning
        return ({ clock: Theme.accentPurple, weather: Theme.accents[1], calendar: Qt.rgba(1, 1, 1, 1), pomodoro: Theme.accents[4],
                  tasks: Theme.success, perf: Theme.accentCyan, music: Media.artTone, battery: Theme.success,
                  games: Theme.accents[1], photo: Theme.accentPurple, ribbit: Theme.accentPurple })[id] ?? Theme.accentPurple
    }
    // reloj «Grande»: sin tarjeta, directo sobre el fondo (y detrás del personaje: services/Depth.qml)
    function bigClock(id) { return id === "clock" && opt("clock", "style", "normal") === "grande" }
    function bgOf(id) { return bigClock(id) ? "ninguno" : opt(id, "bg", "vidrio") }
    function cardTint(id, bg) {
        const b = bg ?? bgOf(id)
        // transparencia elegida a mano (deslizador «Opacidad»): el mismo tono, con esa fuerza
        const a = opt(id, "alpha", -1)
        if (a >= 0 && b !== "ninguno") return Qt.alpha(b === "color" ? hue(id) : Theme.glassBase, a)
        if (b === "color") return Qt.alpha(hue(id), id === "calendar" ? (Theme.isDark ? 0.16 : 0.5) : (Theme.isDark ? 0.34 : 0.42))
        return ({ oscuro: Qt.alpha(Theme.glassBase, 0.85), sutil: Qt.alpha(Theme.glassBase, 0.12), ninguno: "transparent" })[b] ?? Theme.glassSmoke
    }
    function fontFamily(k) { const f = fontChoices.find(c => c[0] === k); return f ? f[2] : Theme.fontUi }

    readonly property var catalog: [
        { id: "clock",    name: "Reloj",       icon: "preferences-system-time-symbolic", desc: "Hora y fecha en tamaño grande", w: 340, h: 170 },
        { id: "weather",  name: "Clima",       icon: "weather-few-clouds-symbolic", desc: "Temperatura y pronóstico", w: 280, h: 170 },
        { id: "music",    name: "Música",      icon: "audio-x-generic-symbolic", desc: "Reproducción actual y controles", w: 380, h: 120 },
        { id: "perf",     name: "Rendimiento", icon: "utilities-system-monitor-symbolic", desc: "CPU, memoria y disco", w: 300, h: 170 },
        { id: "calendar", name: "Calendario",  icon: "x-office-calendar-symbolic", desc: "Vista mensual", w: 300, h: 300 },
        { id: "notes",    name: "Notas",       icon: "accessories-text-editor-symbolic", desc: "Guardado automático", w: 300, h: 220 },
        { id: "pomodoro", name: "Pomodoro",    icon: "alarm-symbolic", desc: "Períodos de enfoque y descanso", w: 300, h: 340 },
        { id: "tasks",    name: "Tareas",      icon: "checkbox-checked-symbolic", desc: "Lista de pendientes", w: 340, h: 360 },
        { id: "battery",  name: "Baterías",    icon: "battery-good-symbolic", desc: "Equipo, audífonos, mouse y celular", w: 340, h: 150 },
        { id: "games",    name: "Juegos",      icon: "applications-games-symbolic", desc: "Acceso a los juegos recientes", w: 400, h: 220 },
        { id: "photo",    name: "Foto",        icon: "image-x-generic-symbolic", desc: "Una foto o tus Imágenes, con cambio cada hora", w: 280, h: 280 },
        { id: "ribbit",   name: "Ribbit",      icon: "user-available-symbolic", desc: "Consultas desde el escritorio", w: 380, h: 64 }
    ]
    property var widgets: []            // [{ id, x, y, stack? }] (stack: los que comparten hueco)
    property var tops: ({})             // { pila: id a la vista }
    property var profiles: []           // [{ name, widgets, opts, tops }]
    property var tasks: []              // [{ text, done }]
    property string notes: ""
    property bool hideIslandClock: false
    property bool clean: false          // «Escritorio limpio» (Super + Mayús + D): widgets ocultos un rato
    // Modo Zen (Super + Mayús + Z): sin barra, dock, íconos ni widgets; la barra y el dock
    // vuelven al llevar el puntero al borde, como con una ventana a pantalla completa
    property bool zen: false
    property real zenFade: 1            // opacidad de íconos del escritorio (1 → 0 al entrar)
    // al iniciar sesión y al desbloquear, los íconos entran con la barra y el dock (no asoman antes que la intro)
    readonly property real iconFade: zenFade * Fusion.chrome
    onZenChanged: { zenAnim.to = zen ? 0 : 1; zenAnim.restart() }
    property NumberAnimation _zenAnim: NumberAnimation {
        id: zenAnim; target: root; property: "zenFade"; duration: Motion.ambient; easing.type: Motion.ambientEasing
    }
    // opciones de cada widget: { clock: { size: "normal", seconds: true, … }, … }
    property var opts: ({})
    function opt(id, k, def) { const o = opts[id]; return o && o[k] !== undefined ? o[k] : def }
    // con el menú del widget abierto no se mueve aunque crezca (se llevaba el menú fuera de la pantalla): al cerrarlo busca lugar
    property string menuOn: ""
    property bool _late: false
    function menuDone(id) { if (menuOn === id) menuOn = ""; if (_late) { _late = false; refit(id) } }
    function setOpt(id, k, v) {
        const o = Object.assign({}, opts); o[id] = Object.assign({}, o[id] || {}); o[id][k] = v
        opts = o
        // el reloj «Grande» se estrena arriba al centro, como en el bloqueo; después se mueve a gusto
        if (id === "clock" && k === "style" && v === "grande" && has(id)) {
            const c = sizeOf(id), s = Quickshell.screens[0], p = Qt.point(((s ? s.width : 1920) - c.w) / 2, 88)
            const q = freeSpot(id, p.x, p.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
            move(id, q.x, q.y)
        }
        if (["shape", "date", "weather", "bar", "seconds", "h12", "style", "days", "hours", "gpu", "graficas", "temp", "cpu", "ram", "disco", "uptime"].includes(k)) { if (menuOn === id) _late = true; else refit(id) }
        save()
    }
    property point menuAt: Qt.point(0, 0)    // dónde se abrió el menú del escritorio
    // «Nueva carpeta»: DesktopIcons la deja en modo renombrar cuando aparece
    property string pendingRename: ""
    // íconos del escritorio: recuadro de selección (pantalla) y teclas reenviadas desde el fondo
    property var band: null                 // { x, y, width, height, add }
    signal bandStarted(bool add)
    signal iconKey(int key, int mods)
    property bool trashFull: false
    // un ícono del escritorio está arrastrándose sobre la Papelera (ella se agranda para recibirlo)
    property bool trashHot: false
    // se soltó algo en la Papelera: pequeño pulso de confirmación
    signal trashDropped()
    // Papelera del dock, en coordenadas de la pantalla principal (la publica el dock): el arrastre de
    // íconos del escritorio también la toma como destino, igual que la Papelera del escritorio
    property rect dockTrash: Qt.rect(0, 0, 0, 0)
    property bool dockTrashHot: false
    signal dockTrashDropped()
    function overDockTrash(gx, gy) {
        return dockTrash.width > 0 && gx >= dockTrash.x && gx <= dockTrash.x + dockTrash.width
            && gy >= dockTrash.y && gy <= dockTrash.y + dockTrash.height
    }
    // ── Archivos hacia el escritorio (scripts/desktop/anura-pegar) ──
    property string filesDir: ""            // la carpeta del escritorio (la informa DesktopIcons)
    // lo cortado con Ctrl+X se ve tenue mientras siga en el portapapeles
    property var cutPaths: []
    function toClipboard(paths, cut) {
        if (!paths.length) return
        if (cut) { cutPaths = paths; cutter.createObject(root, { paths: paths, command: ["anura-pegar", "al-portapapeles", "cortar"].concat(paths) }).running = true }
        else Quickshell.execDetached(["anura-pegar", "al-portapapeles", "copiar"].concat(paths))
        Notifs.toast(cut ? "Cortado" : "Copiado", paths.length === 1 ? paths[0].split("/").pop() : paths.length + " elementos",
                     cut ? "edit-cut-symbolic" : "edit-copy-symbolic")
    }
    // termina cuando otra cosa ocupa el portapapeles o cuando se pega
    Component { id: cutter; Process { property var paths: []; onExited: { if (root.cutPaths === paths) root.cutPaths = []; destroy() } } }
    // de a una: con una copia grande en marcha, lo pegado o soltado se perdía sin decir nada
    function _copying() {
        if (bring.running) Notifs.toast("Hay una copia de archivos en curso", "Inténtalo de nuevo cuando finalice", "folder-download-symbolic")
        return bring.running
    }
    // pega lo copiado o cortado aquí o en Archivos; sin ningún archivo, lo avisa en vez de no hacer nada
    function paste() { if (_copying()) return; if (filesDir) { bring.at = null; bring.pasting = true; bring.command = ["anura-pegar", "pegar", filesDir]; bring.running = true } }
    // soltado en el escritorio, en el punto (x, y) de la pantalla; `into`: una carpeta del escritorio
    signal placed(var names, real x, real y)
    // arrastre que viene de una ventana: por dónde va (null si no hay) y qué se soltó; DesktopIcons decide dónde queda
    property var extDrag: null
    signal dropped(var urls, real x, real y)
    function urlsOf(d) { return (d.urls || []).map(u => String(u)).filter(u => u.startsWith("file://")) }
    // siempre se acepta como copia: el archivo lo mueve el escritorio, y así la app de origen no lo borra por su cuenta
    function dragOver(d, x, y) { if (!d.hasUrls) { d.accepted = false; return } d.accept(Qt.CopyAction); extDrag = Qt.point(x, y) }
    function dropIn(d, x, y) {
        extDrag = null
        const u = urlsOf(d)
        if (!u.length) { d.accepted = false; return }
        d.accept(Qt.CopyAction); dropped(u, x, y)
    }
    function bringIn(urls, x, y, into) {
        if (!urls.length || !filesDir || _copying()) return
        bring.at = into ? null : { x: x, y: y }; bring.pasting = false
        bring.command = ["anura-pegar", "soltar", into || filesDir].concat(urls); bring.running = true
    }
    Process {
        id: bring
        property var at: null
        property bool pasting: false
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").filter(x => x).map(x => x.split("\t")), fin = l.find(x => x[0] === "fin") || ["fin", "0", "0"]
                const done = l.filter(x => x[0] !== "fin"), moved = done.filter(x => x[0] === "movido"), dir = bring.command[2]
                if (done.length && bring.at) root.placed(done.map(x => x[1]), bring.at.x, bring.at.y)
                if (parseInt(fin[2]) > 0) Notifs.toast(bring.pasting ? "No se pudieron pegar todos los archivos" : "No se pudieron mover todos los archivos", "Comprueba el espacio libre y los permisos de los archivos", "dialog-warning-symbolic")
                else if (bring.pasting && !done.length) Notifs.toast("No hay archivos para pegar", "Copia un archivo con Ctrl+C e inténtalo de nuevo", "edit-paste-symbolic")
                else if (!bring.pasting && moved.length)
                    Notifs.toast(dir === root.filesDir ? "Movido al escritorio" : "Movido a " + dir.split("/").pop(), moved.length === 1 ? moved[0][1] : moved.length + " elementos", "user-desktop-symbolic",
                        { actions: [{ t: "Deshacer", a: () => Notifs.run(["anura-pegar", "devolver"].concat(...moved.map(m => [dir + "/" + m[1], m[2]])),
                            ["Devuelto", moved.length === 1 ? moved[0][1] : moved.length + " elementos", "edit-undo-symbolic"], ["No se pudieron devolver todos los archivos", "Es posible que exista otro archivo con el mismo nombre"]) }] })
            }
        }
    }
    function newFolder() { newItem("carpeta") }
    // carpeta o documento de texto nuevo en el escritorio, con nombre libre y listo para renombrar
    function newItem(kind) {
        if (nfProc.running) return
        nfProc.command = ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; mkdir -p "$d"; if [ "$1" = carpeta ]; then b="Carpeta nueva"; e=""; else b="Documento nuevo"; e=".txt"; fi; n="$b$e"; i=2; while [ -e "$d/$n" ]; do n="$b $i$e"; i=$((i+1)); done; if [ "$1" = carpeta ]; then mkdir "$d/$n"; else : > "$d/$n"; fi && echo "$n"', "nuevo", kind]
        nfProc.running = true
    }
    // el nombre se lee cuando la carpeta ya existe: con una espera fija, en un disco lento se renombraba la anterior
    Process {
        id: nfProc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.pendingRename = text.trim() }
        onExited: code => { if (code !== 0) Notifs.toast("No se pudo crear en el escritorio", "Comprueba el espacio libre y los permisos de la carpeta", "dialog-warning-symbolic") }
    }

    // Grilla de acomodo (Frame 16): paso de 162 px; los widgets se pegan a ella
    readonly property int step: 162
    // a la derecha de la columna de íconos (Papelera y archivos del escritorio)
    readonly property point origin: Qt.point(148, 72)
    property var drag: null                  // { id, x, y, w, h } mientras se arrastra
    function snap(x, y) {
        return Qt.point(origin.x + Math.round((x - origin.x) / step) * step,
                        origin.y + Math.round((y - origin.y) / step) * step)
    }

    // Primer hueco libre (sin pisar otro widget) desde (x, y), recorriendo la grilla por cercanía.
    // borde derecho de las columnas de íconos del escritorio (lo informa DesktopIcons): los widgets no pasan de ahí
    property int iconsRight: 0
    readonly property int leftLimit: Math.max(origin.x, iconsRight + 24)
    // si las columnas de íconos crecen (archivos nuevos), los widgets que quedaron encima se corren
    onLeftLimitChanged: Qt.callLater(() => widgets.forEach(w => refit(w.id)))
    // guías de alineación: bordes izquierdo/superior de otros widgets a menos de 12 px
    function alignLines(id, x, y) {
        let gx = null, gy = null
        for (const w of widgets) {
            if (w.id === id) continue
            if (gx === null && Math.abs(w.x - x) < 12) gx = w.x
            if (gy === null && Math.abs(w.y - y) < 12) gy = w.y
        }
        return { x: gx, y: gy }
    }
    function alignTo(id, x, y) { const g = alignLines(id, x, y); return Qt.point(g.x ?? x, g.y ?? y) }
    function freeSpot(id, x, y, w, h, sw, sh) {
        const mine = mates(id)
        const others = widgets.filter(o => !mine.includes(o.id) && !loose(o.id)).map(o => { const c = sizeOf(o.id, true); return { x: o.x, y: o.y, w: c.w, h: c.h } })
        const free = (px, py) => others.every(o => px + w + 8 <= o.x || o.x + o.w + 8 <= px || py + h + 8 <= o.y || o.y + o.h + 8 <= py)
        const inside = (px, py) => px >= leftLimit && py >= origin.y && px + w <= sw - 16 && py + h <= sh - 100
        // antes bastaba con no pisar otro widget: se podía soltar uno encima de los íconos
        if (free(x, y) && inside(x, y)) return Qt.point(x, y)
        // primero los huecos pegados a otro widget (a la derecha o debajo, a 24 px como en arrange()):
        // con solo la grilla quedaban desalineados (un widget nuevo en x 472 bajo otro en x 553)
        const P = (px, py) => Qt.point(Math.round(px), Math.round(py))
        const cands = [P(leftLimit, origin.y)]
        for (const o of others)
            cands.push(P(o.x + o.w + 24, o.y), P(o.x, o.y + o.h + 24), P(o.x + o.w + 24, origin.y), P(leftLimit, o.y + o.h + 24))
        cands.sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))
        for (const c of cands) if (inside(c.x, c.y) && free(c.x, c.y)) return c
        cands.length = 0
        for (let gy = origin.y; gy + h <= sh - 100; gy += step / 2)
            for (let gx = leftLimit; gx + w <= sw - 16; gx += step / 2) cands.push(Qt.point(gx, gy))
        cands.sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))
        for (const c of cands) if (inside(c.x, c.y) && free(c.x, c.y)) return c
        // sin hueco libre: al menos dentro de la pantalla y sobre el dock
        return P(Math.max(leftLimit, Math.min(x, sw - 16 - w)), Math.max(origin.y, Math.min(y, sh - 100 - h)))
    }

    // tamaño real en pantalla, con el tamaño elegido en sus opciones (chico/normal/grande)
    // (DeskWidget usa esta misma cuenta: si difieren, un widget nuevo se encima al que creció)
    // la tarjeta de música es baja y solo crece si la canción tiene letra; mientras se busca la de la
    // canción siguiente conserva su alto, para no encogerse y crecer en cada cambio de tema
    readonly property string _lyr: !Media.active ? "ninguna" : Media.lyricsState
    property bool musicTall: false
    on_LyrChanged: if (_lyr === "ok") musicTall = true; else if (_lyr === "ninguna") musicTall = false
    // agrandado o achicado desde las esquinas (antes: chico, normal o grande)
    readonly property real minScale: 0.6
    readonly property real maxScale: 2.2
    function scaleOf(id) { return Math.max(minScale, Math.min(maxScale, opt(id, "scale", 0) || (({ chico: 0.85, grande: 1.2 })[opt(id, "size", "normal")] ?? 1))) }
    // reserve: el tamaño más grande que puede tomar (al buscar huecos, para no pisar a otro al crecer)
    function sizeOf(id, reserve) {
        const c = info(id) || { w: 300, h: 200 }
        const k = scaleOf(id)
        let w = c.w, h = c.h
        if (id === "music") {
            const st = opt(id, "style", "letras")
            if (st === "portada") { w = 300; h = 410 } else if (st === "letras") { w = 340; h = reserve || musicTall ? 196 : Media.active ? 112 : 96 }
        } else if (id === "ribbit") {
            if (opt(id, "style", "capsula") === "tarjeta") h = 140
        } else if (id === "weather") {
            if (opt(id, "days", false)) h = 196      // con pronóstico: antes se montaba sobre la sensación térmica
            // con los próximos días también a la vista, aire entre las dos filas y bajo la última
            if (opt(id, "hours", false)) h += opt(id, "days", false) ? 90 : 68
        } else if (id === "clock") {
            const st = opt(id, "style", "normal"), date = opt(id, "date", true), bar = opt(id, "bar", true)
            const temp = opt(id, "weather", !has("weather")), long = opt(id, "seconds", false) || opt(id, "h12", Prefs.clock12h)
            if (bigClock(id)) { w = 640; h = date ? 270 : 238 }
            else {
                h = (({ apilado: 250, analogico: 250, texto: 210 })[st] ?? h) - (date ? 0 : 26) - (bar ? 0 : 12)
                // solo la hora: la tarjeta se ciñe a los números
                if (!date && !temp && ["normal", "clasico", "fino", "cristal"].includes(st)) { w = long ? 320 : st === "cristal" ? 270 : 236; h = bar ? 142 : 126 }
                else if (!date && !temp && ["apilado", "analogico"].includes(st)) { w = st === "apilado" ? 150 : 180; h = bar ? 216 : 186 }
            }
        } else if (id === "perf") {
            // Rendimiento crece con las filas que se muestran (GPU) y sus mini gráficas
            const gpu = opt(id, "gpu", false) && SystemStatus.hasGpu
            const lines = (opt(id, "cpu", true) ? 1 : 0) + (opt(id, "ram", true) ? 1 : 0) + (gpu ? 1 : 0)
            const off = ["cpu", "ram", "disco"].filter(k => !opt(id, k, true)).length      // filas apagadas: sin hueco abajo
            h = 170 + (gpu ? 38 : 0) + (opt(id, "graficas", true) ? lines * 24 : 0) + (opt(id, "temp", false) ? 18 : 0) - off * 36 + (off - (gpu ? 1 : 0) > 0 ? 8 : 0) - (opt(id, "uptime", true) ? 0 : 20)
        }
        // forma: más ancho o más alto de verdad (el contenido se reacomoda), no una lupa
        const sh = opt(id, "shape", "normal")
        if (id === "photo" && sh !== "normal") { w = sh === "ancho" ? 440 : 250; h = sh === "ancho" ? 250 : 380 }
        else if (sh === "ancho") w = Math.round(w * 1.45)
        else if (sh === "alto") h = Math.round(h * 1.45)
        return { w: w * k, h: h * k }
    }

    // ── Pilas: varios widgets en el mismo hueco, uno a la vista ──
    function mates(id) { const w = widgets.find(x => x.id === id); return w?.stack ? widgets.filter(x => x.stack === w.stack).map(x => x.id) : [id] }
    function onTop(id) {
        const w = widgets.find(x => x.id === id)
        if (!w?.stack) return true
        const m = mates(id)
        return (m.includes(tops[w.stack]) ? tops[w.stack] : m[0]) === id
    }
    function showTop(id) {
        const w = widgets.find(x => x.id === id)
        if (!w?.stack) return
        const t = Object.assign({}, tops); t[w.stack] = id; tops = t
        saveLater.restart()
    }
    function rotate(id, d) { const m = mates(id); if (m.length > 1) showTop(m[(m.indexOf(id) + d + m.length) % m.length]) }
    property string stackHot: ""             // widget que recibiría al que se arrastra
    // el widget sobre el que está casi por completo el rectángulo (60 % del más chico)
    function stackTarget(id, x, y, w, h) {
        const mine = mates(id)
        for (const o of widgets) {
            if (mine.includes(o.id) || !onTop(o.id)) continue
            const c = sizeOf(o.id)
            const ix = Math.min(x + w, o.x + c.w) - Math.max(x, o.x), iy = Math.min(y + h, o.y + c.h) - Math.max(y, o.y)
            if (ix > 0 && iy > 0 && ix * iy >= 0.6 * Math.min(w * h, c.w * c.h)) return o.id
        }
        return ""
    }
    function join(id, target) {
        const t = widgets.find(x => x.id === target), mine = mates(id)
        if (!t || mine.includes(target)) return
        const key = t.stack || "pila-" + target
        widgets = widgets.map(w => mine.includes(w.id) || w.id === target ? { id: w.id, x: t.x, y: t.y, stack: key } : w)
        showTop(id)
        refit(id)
        save()
    }
    // una pila de uno solo deja de ser pila
    function _unpile() {
        const n = {}
        widgets.forEach(w => { if (w.stack) n[w.stack] = (n[w.stack] || 0) + 1 })
        widgets = widgets.map(w => w.stack && n[w.stack] < 2 ? { id: w.id, x: w.x, y: w.y } : w)
    }
    function leave(id) {
        const w = widgets.find(x => x.id === id)
        if (!w?.stack) return
        widgets = widgets.map(x => x.id === id ? { id: x.id, x: x.x, y: x.y } : x)
        _unpile(); refit(id); save()
    }

    // ── Perfiles: la mesa completa (qué widgets, dónde y cómo se ven) guardada con un nombre ──
    // de fábrica: se acomodan solos según la pantalla
    readonly property var factoryProfiles: [
        { name: "Minimal", ids: ["clock"], o: { clock: { style: "fino", bg: "ninguno" } } },
        { name: "Música",  ids: ["music", "clock"], o: { music: { style: "portada" } } },
        { name: "Estudio", ids: ["tasks", "pomodoro", "calendar", "notes"], o: {} },
        { name: "Juegos",  ids: ["games", "perf", "battery"], o: {} }]
    readonly property var profileNames: factoryProfiles.map(p => p.name).filter(n => !profiles.some(p => p.name === n)).concat(profiles.map(p => p.name))
    function _snapshot(name) { return JSON.parse(JSON.stringify({ name: name, widgets: widgets, opts: opts, tops: tops })) }
    function saveProfile(name) {
        name = (name || "").trim()
        if (!name) return
        profiles = profiles.filter(p => p.name.toLowerCase() !== name.toLowerCase()).concat([_snapshot(name)])
        save()
    }
    function removeProfile(name) { profiles = profiles.filter(p => p.name !== name); save() }
    function applyProfile(name) {
        const find = l => l.find(p => p.name.toLowerCase() === String(name).trim().toLowerCase())
        const p = find(profiles), f = p ? null : find(factoryProfiles)
        if (!p && !f) return false
        // lo que había queda en «Anterior», por si no era lo que se quería
        const back = _snapshot("Anterior")
        if (p) { const c = JSON.parse(JSON.stringify(p)); opts = c.opts || {}; tops = c.tops || {}; widgets = (c.widgets || []).filter(w => info(w.id)) }
        else {
            const o = Object.assign({}, opts)
            for (const k in f.o) o[k] = Object.assign({}, o[k] || {}, f.o[k])
            opts = o; tops = {}; widgets = []
            const s = Quickshell.screens[0]
            for (const id of f.ids) {
                const c = sizeOf(id, true), at = freeSpot(id, leftLimit, origin.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
                widgets = widgets.concat([{ id: id, x: at.x, y: at.y }])
            }
        }
        if (back.name.toLowerCase() !== String(name).trim().toLowerCase()) profiles = profiles.filter(x => x.name !== "Anterior").concat([back])
        widgets.forEach(w => refit(w.id))
        save()
        return true
    }
    // cajas para dibujar el escritorio en pequeño (components/DeskMap): el de ahora, o un conjunto guardado o de fábrica
    function boxesOf(p) {
        if (!p) return widgets.filter(w => onTop(w.id)).map(w => { const c = sizeOf(w.id); return { id: w.id, x: w.x, y: w.y, w: c.w, h: c.h, n: mates(w.id).length } })
        const dim = id => {
            const o = (p.opts || p.o || {})[id] || {}, i = info(id) || { w: 300, h: 200 }
            const big = id === "clock" && o.style === "grande", cover = id === "music" && o.style === "portada"
            const k = o.scale || 1, w = big ? 640 : cover ? 300 : i.w, h = big ? 270 : cover ? 410 : i.h
            return { w: w * k * (o.shape === "ancho" ? 1.45 : 1), h: h * k * (o.shape === "alto" ? 1.45 : 1) }
        }
        if (p.widgets) {
            const seen = {}
            return p.widgets.filter(w => {
                if (!info(w.id)) return false
                if (!w.stack) return true
                if (seen[w.stack]) return false
                return seen[w.stack] = true
            }).map(w => Object.assign({ id: w.id, x: w.x, y: w.y, n: w.stack ? p.widgets.filter(o => o.stack === w.stack).length : 1 }, dim(w.id)))
        }
        // de fábrica: en columnas desde la izquierda, parecido a como quedarán
        const H = Quickshell.screens[0]?.height ?? 1080, out = []
        let x = leftLimit, y = origin.y, wide = 0
        for (const id of p.ids) {
            const d = dim(id)
            if (y > origin.y && y + d.h > H - 100) { x += wide + 24; y = origin.y; wide = 0 }
            out.push(Object.assign({ id: id, x: x, y: y }, d)); y += d.h + 24; wide = Math.max(wide, d.w)
        }
        return out
    }
    function profile(name) { return profiles.find(p => p.name === name) ?? factoryProfiles.find(p => p.name === name) ?? null }
    // cambia algo de la mesa y deja «Deshacer» en el aviso
    function _undoable(title, body, icon, change) {
        const was = _snapshot(""), kept = profiles
        change()
        Notifs.toast(title, body, icon, { actions: [{ t: "Deshacer", a: () => { opts = was.opts; tops = was.tops; widgets = was.widgets; profiles = kept; save() } }] })
    }
    function useProfile(name) { _undoable("Conjunto «" + name + "» puesto", "", "view-app-grid-symbolic", () => applyProfile(name)) }
    function dropProfile(name) { _undoable("Conjunto «" + name + "» borrado", "Los widgets no se modificaron", "user-trash-symbolic", () => removeProfile(name)) }
    function tidy() { _undoable("Widgets ordenados", "", "view-grid-symbolic", () => arrange("dashboard")) }
    function clearAll() { _undoable("Escritorio sin widgets", "", "list-remove-symbolic", () => { widgets = []; tops = {}; save() }) }
    // soltado desde la galería: justo ahí, o en el hueco libre más cercano
    function placeAt(id, x, y) {
        if (!has(id)) toggle(id)
        const a = alignTo(id, x, y)
        move(id, a.x, a.y)
        refit(id)
        save()
    }
    // tras cambiar el tamaño de un widget: si ahora pisa a otro (o se sale), pasa al hueco libre más cercano
    function refit(id) {
        const w = widgets.find(x => x.id === id)
        if (!w || loose(id)) return
        const all = mates(id).map(m => sizeOf(m, true)), s = Quickshell.screens[0]
        const c = { w: Math.max(...all.map(a => a.w)), h: Math.max(...all.map(a => a.h)) }
        const p = freeSpot(id, w.x, w.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
        if (p.x !== w.x || p.y !== w.y) move(id, p.x, p.y)
    }
    // sin tarjeta (reloj «Grande» o fondo «Ninguno»): se deja justo donde se suelta, también sobre otro widget
    function loose(id) { return bgOf(id) === "ninguno" }
    function resize(id, scale, x, y) {
        const o = Object.assign({}, opts); o[id] = Object.assign({}, o[id] || {}, { scale: Math.round(scale * 100) / 100 })
        opts = o
        move(id, Math.round(x), Math.round(y))
        refit(id)
        save()
    }
    function has(id) { return widgets.some(w => w.id === id) }
    function info(id) { return catalog.find(c => c.id === id) }
    // lo que cambió la persona; el clima recién puesto trae «Por horas» y eso no cuenta
    function touched(id) { const o = opts[id] || {}, s = _seed(id); return Object.keys(o).some(k => !(k === "alpha" && o[k] === -1) && o[k] !== s[k]) }
    function _seed(id) { return id === "weather" ? { hours: true } : {} }
    function _putOpts(id, v) { const o = Object.assign({}, opts); o[id] = v; opts = o; if (id === "pomodoro") Focus.setDurations(opt(id, "focus", 25), opt(id, "break", 5)); refit(id); save() }
    function resetOpts(id) {
        const old = opts[id] || {}, at = widgets.find(w => w.id === id)
        _putOpts(id, _seed(id))
        Notifs.toast((info(id)?.name ?? "Widget") + " como al principio", "Tamaño, colores y opciones", "edit-undo-symbolic",
                     { actions: [{ t: "Deshacer", a: () => { _putOpts(id, old); if (at && has(id)) move(id, at.x, at.y) } }] })
    }
    // desde el menú del widget: vuelve a su lugar si fue sin querer
    function takeOff(id) {
        const old = widgets.find(w => w.id === id)
        if (!old) return
        toggle(id)
        Notifs.toast((info(id)?.name ?? "Widget") + " quitado del escritorio", "", "list-remove-symbolic",
                     { actions: [{ t: "Deshacer", a: () => { if (!has(id)) { widgets = widgets.concat([old]); save() } } }] })
    }
    function toggle(id) {
        if (has(id)) { widgets = widgets.filter(w => w.id !== id); _unpile() }
        else {
            if (!opts[id]) { const o = Object.assign({}, opts); o[id] = _seed(id); opts = o }
            const c = sizeOf(id, true)
            const s = Quickshell.screens[0]
            const p = freeSpot(id, origin.x, origin.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
            widgets = widgets.concat([{ id: id, x: p.x, y: p.y }])
        }
        save()
    }
    // Distribución de widgets (Personalizar › Estilos): reacomoda los actuales
    // cada caja en el hueco más alto, y de esos el de más a la izquierda. Por filas enteras se perdía lo que sobra bajo las
    // tarjetas cortas. Si en el orden de siempre no caben todas, se prueban otros (con tope) y queda el que más coloca
    function pack(boxes, x0, y0, x1, y1) {
        let best = [], tries = 0
        const spot = (put, b) => {
            const xs = [x0].concat(put.map(o => o.x + o.w + 24)).sort((p, q) => p - q)
            const ys = [y0].concat(put.map(o => o.y + o.h + 24)).sort((p, q) => p - q)
            for (const y of ys) {
                if (y + b.h > y1) return null
                for (const x of xs)
                    if (x + b.w <= x1 && put.every(o => x + b.w + 24 <= o.x || o.x + o.w + 24 <= x || y + b.h + 24 <= o.y || o.y + o.h + 24 <= y)) return { x: x, y: y }
            }
            return null
        }
        const go = (put, rest) => {
            if (put.length > best.length) best = put
            if (!rest.length) return true
            for (let i = 0; i < rest.length && tries < 3000; i++) {
                tries++
                const p = spot(put, rest[i])
                if (p && go(put.concat([{ id: rest[i].id, x: p.x, y: p.y, w: rest[i].w, h: rest[i].h }]), rest.filter((_, j) => j !== i))) return true
            }
            return false
        }
        go([], boxes)
        const r = {}
        for (const p of best) r[p.id] = { x: p.x, y: p.y }
        return r
    }
    // en columna a la izquierda, a la derecha, en grilla, o los deja como están.
    // Con el tamaño real de cada uno (estilo, forma y escala): con el de catálogo, los agrandados se montaban
    function arrange(mode) {
        if (mode === "clean" || widgets.length === 0) return
        const W = Quickshell.screens[0]?.width ?? 1920
        const H = Quickshell.screens[0]?.height ?? 1080
        const done = {}, heads = widgets.filter(w => !w.stack || widgets.find(x => x.stack === w.stack) === w)
        const boxes = heads.map(w => {
            const all = mates(w.id).map(m => sizeOf(m, true))      // los de una pila van juntos
            return { id: w.id, w: Math.max(...all.map(a => a.w)), h: Math.max(...all.map(a => a.h)) }
        })
        const at = {}
        if (mode === "dashboard") {
            const got = pack(boxes, leftLimit, origin.y, W - 40, H - 100)
            // sin lugar: abajo a la derecha, y refit() le busca el hueco más cercano
            for (const b of boxes) at[b.id] = got[b.id] ?? { x: W - 40 - b.w, y: H - 100 - b.h }
        } else {
            // columnas desde el borde elegido; sin pisar la Papelera ni los archivos
            let used = 0, y = origin.y, col = []
            const flush = () => {
                const cw = Math.max(0, ...col.map(b => b.w))
                for (const b of col) at[b.id].x = mode === "izquierda" ? leftLimit + used : W - 40 - used - b.w
                used += cw + 24; col = []; y = origin.y
            }
            for (const b of boxes) {
                if (col.length && y + b.h > H - 100) flush()
                at[b.id] = { x: 0, y: y }; col.push(b); y += b.h + 24
            }
            flush()
        }
        for (const w of heads) if (w.stack) done[w.stack] = at[w.id]
        widgets = widgets.map(w => {
            const p = w.stack ? done[w.stack] : at[w.id]
            return Object.assign({}, w, { x: Math.round(p.x), y: Math.round(p.y) })
        })
        widgets.forEach(w => refit(w.id))      // si no cabían todos, al hueco libre más cercano
        save()
    }
    function move(id, x, y) {
        const m = mates(id)
        widgets = widgets.map(w => m.includes(w.id) ? Object.assign({}, w, { x: Math.round(x), y: Math.round(y) }) : w)
        save()
    }
    function addTask(t) { if (t.trim()) { tasks = tasks.concat([{ text: t.trim(), done: false }]); save() } }
    function toggleTask(i) { tasks = tasks.map((t, j) => j === i ? { text: t.text, done: !t.done } : t); save() }
    // borrar se puede deshacer desde el aviso: cada tarea vuelve a su lugar, sin tocar lo que se agregó después
    signal restoring(var change)    // la lista a la vista hace el cambio sin moverse de donde estaba
    function _drop(gone, title, body) {
        const back = tasks.map((t, i) => [i, t]).filter(p => gone(p[1], p[0]))
        if (!back.length) return
        tasks = tasks.filter((t, i) => !gone(t, i)); save()
        Notifs.toast(title, body, "user-trash-symbolic", { actions: [{ t: "Deshacer", a: () => { let done = false; const put = () => { if (done) return; done = true; const l = tasks.slice(); for (const p of back) l.splice(Math.min(p[0], l.length), 0, p[1]); tasks = l; save() }; restoring(put); put() } }] })
    }
    function clearDone() { const n = tasks.filter(t => t.done).length; _drop(t => t.done, n === 1 ? "1 tarea borrada" : n + " tareas borradas", "Tareas completadas") }
    function removeTask(i) { _drop((t, j) => j === i, "Tarea borrada", tasks[i]?.text ?? "") }
    function setNotes(t) { notes = t; saveLater.restart() }
    function setHideIslandClock(v) { hideIslandClock = v; save() }

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/desk.json"
    property bool _loaded: false
    function save() {
        if (!_loaded) return
        file.setText(JSON.stringify({ widgets: widgets, tasks: tasks, notes: notes, hideIslandClock: hideIslandClock, opts: opts, tops: tops, profiles: profiles }, null, 1))
    }
    Timer { id: saveLater; interval: 800; onTriggered: root.save() }

    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.tops = j.tops || {}
                root.profiles = j.profiles || []
                root.widgets = j.widgets || []
                root.tasks = j.tasks || []
                root.notes = j.notes || ""
                root.hideIslandClock = !!j.hideIslandClock
                root.opts = j.opts || {}
            } catch (e) {
                // dañado: se guarda una copia antes de empezar de nuevo (ahí están las notas y las tareas)
                if (text().trim() !== "") Quickshell.execDetached(["cp", "-f", root.path, root.path + ".danado"])
            }
            root._loaded = true
            // los que quedaron guardados encima de los íconos (o de otro widget) pasan al hueco libre más cercano
            Qt.callLater(() => root.widgets.forEach(w => root.refit(w.id)))
        }
        onLoadFailed: {
            root._loaded = true
            Quickshell.execDetached(["mkdir", "-p", root.path.replace(/\/[^\/]*$/, "")])
        }
    }
}
