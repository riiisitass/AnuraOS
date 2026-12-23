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
        ["fino", "Fino", "12:00", Font.Thin], ["apilado", "Apilado", "12<br>00", Font.Black], ["texto", "Texto", "las<br><b>doce</b>", Font.Normal],
        ["cristal", "Cristal", "12:00", Font.Black],
        ["analogico", "Analógico", "", 0, "preferences-system-time-symbolic"], ["puntos", "Puntos", "", 0, "view-app-grid-symbolic"]]
    readonly property var fontChoices: [
        ["sistema", "Sistema", Theme.fontUi], ["redonda", "Redonda", Theme.fontRounded], ["geometrica", "Geométrica", Theme.fontGeometric],
        ["clasica", "Clásica", Theme.fontSerif], ["mono", "Mono", Theme.fontMono], ["mano", "A mano", Theme.fontHand]]
    readonly property var bgChoices: [["vidrio", "Vidrio"], ["color", "Color"], ["oscuro", "Oscuro"], ["sutil", "Sutil"], ["ninguno", "Ninguno"]]
    // «Color» (opcional): vidrio teñido con el color propio de cada widget, como los de iOS 26
    function hue(id) {
        if (id === "notes") return ({ morado: Theme.accentPurple, cian: Theme.accentCyan })[opt("notes", "color", "amarillo")] ?? Theme.warning
        return ({ clock: Theme.accentPurple, weather: Theme.accents[1], calendar: Qt.rgba(1, 1, 1, 1), pomodoro: Theme.accents[4],
                  tasks: Theme.success, perf: Theme.accentCyan, music: Theme.accentPurple })[id] ?? Theme.accentPurple
    }
    function bgOf(id) { return opt(id, "bg", "vidrio") }
    function cardTint(id, bg) {
        const b = bg ?? bgOf(id)
        if (b === "color") return Qt.alpha(hue(id), id === "calendar" ? (Theme.isDark ? 0.16 : 0.5) : (Theme.isDark ? 0.34 : 0.42))
        return ({ oscuro: Qt.alpha(Theme.glassBase, 0.85), sutil: Qt.alpha(Theme.glassBase, 0.12), ninguno: "transparent" })[b] ?? Theme.glassSmoke
    }
    function fontFamily(k) { const f = fontChoices.find(c => c[0] === k); return f ? f[2] : Theme.fontUi }

    readonly property var catalog: [
        { id: "clock",    name: "Reloj",       icon: "preferences-system-time-symbolic", desc: "Hora y fecha grandes", w: 340, h: 170 },
        { id: "weather",  name: "Clima",       icon: "weather-few-clouds-symbolic", desc: "Temperatura y pronóstico", w: 280, h: 170 },
        { id: "music",    name: "Música",      icon: "audio-x-generic-symbolic", desc: "Lo que suena y sus controles", w: 380, h: 120 },
        { id: "perf",     name: "Rendimiento", icon: "utilities-system-monitor-symbolic", desc: "CPU, memoria y disco", w: 300, h: 170 },
        { id: "calendar", name: "Calendario",  icon: "x-office-calendar-symbolic", desc: "El mes con el día de hoy", w: 300, h: 300 },
        { id: "notes",    name: "Notas",       icon: "accessories-text-editor-symbolic", desc: "Una nota rápida que se guarda sola", w: 300, h: 220 },
        { id: "pomodoro", name: "Pomodoro",    icon: "alarm-symbolic", desc: "Bloques de enfoque y descanso", w: 300, h: 340 },
        { id: "tasks",    name: "Tareas",      icon: "checkbox-checked-symbolic", desc: "Lista de pendientes", w: 340, h: 360 }
    ]
    property var widgets: []            // [{ id, x, y }]
    property var tasks: []              // [{ text, done }]
    property string notes: ""
    property bool hideIslandClock: false
    property bool clean: false          // «Escritorio limpio» (Super + Mayús + D): widgets ocultos un rato
    // Modo Zen (Super + Mayús + Z): sin barra, dock, íconos ni widgets; la barra y el dock
    // vuelven al llevar el puntero al borde, como con una ventana a pantalla completa
    property bool zen: false
    property real zenFade: 1            // opacidad de íconos del escritorio (1 → 0 al entrar)
    onZenChanged: { zenAnim.to = zen ? 0 : 1; zenAnim.restart() }
    property NumberAnimation _zenAnim: NumberAnimation {
        id: zenAnim; target: root; property: "zenFade"; duration: Motion.ambient; easing.type: Motion.ambientEasing
    }
    // opciones de cada widget: { clock: { size: "normal", seconds: true, … }, … }
    property var opts: ({})
    function opt(id, k, def) { const o = opts[id]; return o && o[k] !== undefined ? o[k] : def }
    function setOpt(id, k, v) {
        const o = Object.assign({}, opts); o[id] = Object.assign({}, o[id] || {}); o[id][k] = v
        opts = o
        if (k === "size") refit(id)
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
    // Pegar en el escritorio los archivos copiados (Thunar o Ctrl+C en el escritorio: text/uri-list)
    // pega en el escritorio los archivos copiados (Ctrl+C en Archivos); sin ninguno, lo avisa
    // en vez de no hacer nada
    function paste() {
        pasteProc.running = false
        pasteProc.running = true
    }
    Process {
        id: pasteProc
        command: ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; n=0; for u in $(wl-paste -t text/uri-list 2>/dev/null | tr -d "\\r"); do case "$u" in file://*) p=$(python3 -c "import sys,urllib.parse;print(urllib.parse.unquote(sys.argv[1][7:]))" "$u"); [ -e "$p" ] && cp -rn -- "$p" "$d"/ && n=$((n+1));; esac; done; echo $n']
        stdout: StdioCollector {
            onStreamFinished: if (parseInt(text) === 0)
                Notifs.toast("No hay archivos para pegar", "Copia un archivo en Archivos con Ctrl+C y pégalo aquí", "edit-paste-symbolic")
        }
    }
    function newFolder() { newItem("carpeta") }
    // carpeta o documento de texto nuevo en el escritorio, con nombre libre y listo para renombrar
    function newItem(kind) {
        Quickshell.execDetached(["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; mkdir -p "$d"; if [ "$1" = carpeta ]; then b="Carpeta nueva"; e=""; else b="Documento nuevo"; e=".txt"; fi; n="$b$e"; i=2; while [ -e "$d/$n" ]; do n="$b $i$e"; i=$((i+1)); done; if [ "$1" = carpeta ]; then mkdir "$d/$n"; else : > "$d/$n"; fi && echo "$n" > "${XDG_RUNTIME_DIR:-/tmp}/anura-carpeta-nueva"', "nuevo", kind])
        _nfArmed = true
        newFolderName.restart()
    }
    property bool _nfArmed: false
    Timer { id: newFolderName; interval: 250; onTriggered: nfFile.reload() }
    FileView {
        id: nfFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/anura-carpeta-nueva"
        blockLoading: false
        printErrors: false
        onLoaded: if (root._nfArmed) { root._nfArmed = false; root.pendingRename = text().trim() }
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
        const others = widgets.filter(o => o.id !== id).map(o => { const c = sizeOf(o.id, true); return { x: o.x, y: o.y, w: c.w, h: c.h } })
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
        return Qt.point(x, y)
    }

    // tamaño real en pantalla, con el tamaño elegido en sus opciones (chico/normal/grande)
    // (DeskWidget usa esta misma cuenta: si difieren, un widget nuevo se encima al que creció)
    // la tarjeta de música es baja y solo crece si la canción tiene letra; mientras se busca la de la
    // canción siguiente conserva su alto, para no encogerse y crecer en cada cambio de tema
    readonly property string _lyr: !Media.active ? "ninguna" : Media.lyricsState
    property bool musicTall: false
    on_LyrChanged: if (_lyr === "ok") musicTall = true; else if (_lyr === "ninguna") musicTall = false
    // reserve: el tamaño más grande que puede tomar (al buscar huecos, para no pisar a otro al crecer)
    function sizeOf(id, reserve) {
        const c = info(id) || { w: 300, h: 200 }
        const k = ({ chico: 0.85, normal: 1, grande: 1.2 })[opt(id, "size", "normal")] ?? 1
        let w = c.w, h = c.h
        if (id === "music") {
            const st = opt(id, "style", "letras")
            if (st === "portada") { w = 300; h = 410 } else if (st === "letras") { w = 340; h = reserve || musicTall ? 196 : Media.active ? 112 : 96 }
        } else if (id === "weather") {
            if (opt(id, "days", false)) h = 196      // con pronóstico: antes se montaba sobre la sensación térmica
        } else if (id === "clock") {
            h = ({ apilado: 250, analogico: 250, texto: 210 })[opt(id, "style", "normal")] ?? h
        } else if (id === "perf") {
            // Rendimiento crece con las filas que se muestran (GPU) y sus mini gráficas
            const gpu = opt(id, "gpu", false) && SystemStatus.hasGpu
            const lines = (opt(id, "cpu", true) ? 1 : 0) + (opt(id, "ram", true) ? 1 : 0) + (gpu ? 1 : 0)
            h = 170 + (gpu ? 38 : 0) + (opt(id, "graficas", true) ? lines * 24 : 0) + (opt(id, "temp", false) ? 18 : 0)
        }
        return { w: w * k, h: h * k }
    }
    // tras cambiar el tamaño de un widget: si ahora pisa a otro (o se sale), pasa al hueco libre más cercano
    function refit(id) {
        const w = widgets.find(x => x.id === id)
        if (!w) return
        const c = sizeOf(id, true), s = Quickshell.screens[0]
        const p = freeSpot(id, w.x, w.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
        if (p.x !== w.x || p.y !== w.y) move(id, p.x, p.y)
    }
    function has(id) { return widgets.some(w => w.id === id) }
    function info(id) { return catalog.find(c => c.id === id) }
    function toggle(id) {
        if (has(id)) widgets = widgets.filter(w => w.id !== id)
        else {
            const c = sizeOf(id, true)
            const s = Quickshell.screens[0]
            const p = freeSpot(id, origin.x, origin.y, c.w, c.h, s ? s.width : 1920, s ? s.height : 1080)
            widgets = widgets.concat([{ id: id, x: p.x, y: p.y }])
        }
        save()
    }
    // Distribución de widgets (Personalizar › Estilos): reacomoda los actuales
    // en columna a la izquierda, a la derecha, en grilla, o los deja como están.
    function arrange(mode) {
        if (mode === "clean" || widgets.length === 0) return
        const W = Quickshell.screens[0]?.width ?? 1920
        const H = Quickshell.screens[0]?.height ?? 1080
        // desde origin: la columna de la izquierda es de la Papelera y los archivos del escritorio
        let y = origin.y, col = 0
        widgets = widgets.map((w, i) => {
            const c = info(w.id) ?? { w: 300, h: 200 }
            let p
            if (mode === "dashboard") {
                p = { x: origin.x + (i % 3) * (360 + 24), y: origin.y + Math.floor(i / 3) * (380 + 24) }
            } else {
                if (y + c.h > H - 100) { y = origin.y; col++ }
                const px = mode === "izquierda" ? origin.x + col * 380 : W - 40 - c.w - col * 380
                p = { x: px, y: y }
                y += c.h + 24
            }
            return { id: w.id, x: p.x, y: p.y }
        })
        save()
    }
    function move(id, x, y) {
        widgets = widgets.map(w => w.id === id ? { id: id, x: Math.round(x), y: Math.round(y) } : w)
        save()
    }
    function addTask(t) { if (t.trim()) { tasks = tasks.concat([{ text: t.trim(), done: false }]); save() } }
    function toggleTask(i) { tasks = tasks.map((t, j) => j === i ? { text: t.text, done: !t.done } : t); save() }
    function clearDone() { tasks = tasks.filter(t => !t.done); save() }
    function removeTask(i) { tasks = tasks.filter((t, j) => j !== i); save() }
    function setNotes(t) { notes = t; saveLater.restart() }
    function setHideIslandClock(v) { hideIslandClock = v; save() }

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/desk.json"
    property bool _loaded: false
    function save() {
        if (!_loaded) return
        file.setText(JSON.stringify({ widgets: widgets, tasks: tasks, notes: notes, hideIslandClock: hideIslandClock, opts: opts }, null, 1))
    }
    Timer { id: saveLater; interval: 800; onTriggered: root.save() }

    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.widgets = j.widgets || []
                root.tasks = j.tasks || []
                root.notes = j.notes || ""
                root.hideIslandClock = !!j.hideIslandClock
                root.opts = j.opts || {}
            } catch (e) {}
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
