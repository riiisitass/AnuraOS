import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Archivos y carpetas de ~/Escritorio como íconos, en columnas bajo la Papelera.
// Clic: selecciona (Ctrl suma). Doble clic o Enter: abre. F2: renombra.
// Supr o clic derecho › Mover a la papelera: a la papelera (gio trash).
// Arrastrar íconos: sobre la Papelera van a la papelera; sobre una carpeta, adentro.
// Recuadro de selección: se arrastra sobre el escritorio libre (Background → Desk.band).
// Sin sondeo: inotifywait avisa cuando cambia ~/Escritorio o la papelera.
PanelWindow {
    id: win
    required property var screenRef
    screen: screenRef

    WlrLayershell.namespace: "anura-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    // al renombrar, teclado exclusivo: así se puede escribir aunque se haya llegado desde el menú
    WlrLayershell.keyboardFocus: renaming !== "" ? WlrKeyboardFocus.Exclusive : layerKeys.mode
    exclusionMode: ExclusionMode.Ignore
    // pantalla completa, pero solo la grilla recibe clics (mask); al arrastrar, toda la ventana,
    // para que el ícono se vea encima de la Papelera
    anchors { top: true; left: true; right: true; bottom: true }
    readonly property int topY: Theme.barMargin + Theme.barHeight + Theme.space6 + (Prefs.deskTrash ? 96 + Theme.space2 : 0)
    readonly property int leftX: Theme.barMargin + Theme.space4
    color: "transparent"
    // sigue visible mientras vuela el último ícono a la Papelera (si no, se iba con él)
    property int flying: 0
    visible: Prefs.showDesktopFiles && (files.length > 0 || flying > 0) && Desk.zenFade > 0.01
    contentItem.opacity: Desk.iconFade * Math.min(1, Fusion.chrome * 2)
    // al arrastrar o al renombrar, toda la ventana (renombrando, un clic en el escritorio vacío tiene
    // que llegar aquí para confirmar el nombre); si no, solo la casilla de cada ícono (con íconos
    // sueltos por la pantalla, el recuadro que los envolvía tapaba el escritorio: ni menú ni selección)
    mask: win.dragging || win.renaming !== "" ? fullMask : iconsMask
    Region { id: fullMask; item: full }
    Region { id: iconsMask; regions: iconRegions.instances }
    Variants {
        id: iconRegions
        model: win.place
        Region {
            required property var modelData
            x: win.leftX + (modelData?.c ?? 0) * 96
            y: win.topY + (modelData?.r ?? 0) * win.cell
            width: 96; height: win.cell
        }
    }
    Item { id: full; anchors.fill: parent }
    DropArea {
        anchors.fill: parent
        onEntered: d => Desk.dragOver(d, d.x, d.y)
        onPositionChanged: d => Desk.dragOver(d, d.x, d.y)
        onExited: Desk.extDrag = null
        onDropped: d => Desk.dropIn(d, d.x, d.y)
    }
    // lo soltado desde una ventana: sobre una carpeta entra en ella; lo que ya era del escritorio solo cambia de casilla
    property var pendingPlace: null
    Connections {
        target: Desk
        enabled: win.onMain
        function onDropped(urls, x, y) {
            const own = urls.map(u => { try { return decodeURIComponent(u.slice(7)) } catch (e) { return u } })
                .filter(p => p.startsWith(win.dir + "/") && p.indexOf("/", win.dir.length + 1) < 0).map(p => p.slice(win.dir.length + 1))
            const t = win.hitAt(x, y), f = win.files.find(z => z.name === t), cl = win.cellAt(x, y)
            if (f && f.dir && own.indexOf(t) < 0) { Desk.bringIn(urls, x, y, win.path(t)); win.folderDropped(t); return }
            if (own.length === urls.length) { if (cl) win.placeAt(own, cl.c, cl.r) }
            else { win.placeAt([], 0, 0); Desk.bringIn(urls, x, y) }     // los que ya están se quedan donde se ven
        }
        // recién llegados: a la casilla donde se soltaron, cuando ya estén en la lista
        function onPlaced(names, x, y) { const cl = win.cellAt(x, y); win.pendingPlace = cl ? { names: names, c: cl.c, r: cl.r } : null; refresh.restart() }
    }
    // ── Llevar íconos a una ventana: sobre el escritorio el arrastre es interno (casillas, papelera, carpetas); al
    // pasar por encima de una ventana sigue como arrastre del sistema, que cualquier app puede recibir ──
    property var winRects: []
    property bool handed: false          // ya va por cuenta del sistema: hasta soltar, el ratón no empieza otro arrastre
    function readWindows() {
        const ws = Hyprland.focusedWorkspace, ox = screenRef.x, oy = screenRef.y
        winRects = Hyprland.toplevels.values.filter(h => h.workspace && ws && h.workspace.id === ws.id).map(h => h.lastIpcObject)
            .filter(o => o && o.at && o.size && !o.hidden).map(o => Qt.rect(o.at[0] - ox, o.at[1] - oy, o.size[0], o.size[1]))
    }
    function overWindow(g) { return winRects.some(r => g.x >= r.x && g.x <= r.x + r.width && g.y >= r.y && g.y <= r.y + r.height) }
    function handOver() {
        const names = sel.indexOf(dragName) >= 0 ? sel.slice() : [dragName], f = files.find(x => x.name === names[0])
        handed = true; dragging = false; dragD = Qt.point(0, 0)
        out.Drag.mimeData = { "text/uri-list": names.map(n => String(Paths.url(path(n)))).join("\r\n") + "\r\n" }
        out.Drag.imageSource = f ? Quickshell.iconPath(iconFor(f), true) : ""
        Qt.callLater(() => out.Drag.active = true)
    }
    Item {
        id: out
        Drag.dragType: Drag.Automatic      // al activarse arranca el arrastre del sistema
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.imageSourceSize: Qt.size(48, 48)
        Drag.hotSpot: Qt.point(24, 24)
        Drag.onDragFinished: { Drag.active = false; refresh.restart() }
    }

    readonly property int cell: 104
    // hasta dónde llegan las columnas de íconos: los widgets se acomodan a la derecha de esto
    Binding {
        target: Desk; property: "iconsRight"
        when: win.screenRef === Quickshell.screens[0]
        // un ícono llevado lejos no empuja los widgets: cuenta solo el bloque de columnas que harían falta juntos
        value: win.visible ? win.leftX + Math.min(win.maxCol + 1, Math.ceil(win.files.length / win.rows)) * 96 : 0
    }
    readonly property int rows: Math.max(1, Math.floor((screenRef.height - topY - Theme.barMargin - Theme.dockHeight - Theme.space6) / cell))
    // arrastre de íconos
    property bool dragging: false
    property string dragName: ""
    property point dragD: Qt.point(0, 0)
    readonly property rect trashRect: Qt.rect(leftX, Theme.barMargin + Theme.barHeight + Theme.space6, 96, 96)
    // ── Ubicación libre en la grilla: cada ícono queda en la casilla donde lo soltaste ──
    // (Prefs.iconPos); los que no tienen casilla guardada ocupan los primeros huecos, por columnas.
    readonly property int cols: Math.max(1, Math.floor((screenRef.width - leftX - Theme.barMargin) / 96))
    // casilla n-ésima contando por columnas: 0 es arriba a la izquierda, luego hacia abajo
    function casilla(n) { return { c: Math.floor(n / rows), r: n % rows } }
    function indice(c, r) { return c * rows + r }
    // primera casilla libre desde «n» en el mapa de ocupadas (un arreglo de cols × rows), o -1
    function libreDesde(ocupadas, n) {
        for (let k = Math.max(0, n); k < ocupadas.length; k++) if (!ocupadas[k]) return k
        return -1
    }
    readonly property var place: {
        const total = cols * rows, ocupadas = new Array(total).fill(false), guardadas = Prefs.iconPos || ({})
        // primero los que tienen casilla guardada y válida; después el resto, en los huecos que queden
        const resultado = files.map(f => {
            const g = guardadas[f.name]
            if (!g || g[0] < 0 || g[0] >= cols || g[1] < 0 || g[1] >= rows) return null
            const n = indice(g[0], g[1])
            if (ocupadas[n]) return null
            ocupadas[n] = true
            return { c: g[0], r: g[1] }
        })
        let cursor = 0
        for (let i = 0; i < resultado.length; i++) {
            if (resultado[i]) continue
            const n = libreDesde(ocupadas, cursor)
            // sin huecos (pantalla llena): se apila al final, fuera de la vista, como antes
            const k = n < 0 ? total + i : n
            if (n >= 0) ocupadas[n] = true
            resultado[i] = casilla(k)
            cursor = k + 1
        }
        return resultado
    }
    readonly property int maxCol: place.reduce((m, p) => Math.max(m, p ? p.c : 0), 0)
    readonly property int maxRow: place.reduce((m, p) => Math.max(m, p ? p.r : 0), 0)
    function cellAt(gx, gy) {       // casilla bajo el punto (coordenadas de pantalla), o null
        const lx = gx - leftX, ly = gy - topY
        if (lx < -48 || ly < -cell / 2) return null
        return { c: Math.max(0, Math.min(cols - 1, Math.floor(lx / 96))), r: Math.max(0, Math.min(rows - 1, Math.floor(ly / cell))) }
    }
    function hitAt(gx, gy) {        // nombre del ícono bajo el punto (coordenadas de pantalla)
        const lx = gx - leftX, ly = gy - topY
        if (lx < 0 || ly < 0) return ""
        const c = Math.floor(lx / 96), r = Math.floor(ly / cell)
        const i = place.findIndex(p => p && p.c === c && p.r === r)
        return i >= 0 ? files[i].name : ""
    }
    // deja los íconos arrastrados en la casilla elegida (y los siguientes en los huecos que sigan)
    function placeAt(names, c0, r0) {
        const total = cols * rows, ocupadas = new Array(total).fill(false), pos = {}
        // los que no se mueven se quedan donde se ven ahora y reservan su casilla
        files.forEach((f, i) => {
            if (names.indexOf(f.name) >= 0) return
            pos[f.name] = [place[i].c, place[i].r]
            const n = indice(place[i].c, place[i].r)
            if (n < total) ocupadas[n] = true
        })
        // los movidos van a la casilla elegida y, si hay varios, a los huecos siguientes
        let desde = indice(c0, r0)
        for (const nombre of names) {
            const n = libreDesde(ocupadas, desde)
            if (n < 0) break
            ocupadas[n] = true
            const k = casilla(n)
            pos[nombre] = [k.c, k.r]
            desde = n + 1
        }
        // guardadas de íconos que siguen en pantalla pero no se tocaron quedan; las de archivos que ya no están, no
        Prefs.set("iconPos", pos)
    }
    // orden elegido por el usuario: los acomodados primero, en su lugar; los nuevos al final
    function rank(f) { const i = Prefs.iconOrder.indexOf(f.name); return i < 0 ? 100000 : i }
    function slotAt(gx, gy) {
        const lx = gx - leftX, ly = gy - topY
        if (lx < -48 || ly < -cell / 2) return -1
        const c = Math.max(0, Math.floor(lx / 96)), r = Math.max(0, Math.min(rows - 1, Math.floor(ly / cell)))
        return c * rows + r
    }
    // soltar sobre un hueco o sobre otro ícono que no es carpeta: los arrastrados se acomodan ahí
    function reorder(names, slot) {
        const rest = files.filter(f => names.indexOf(f.name) < 0)
        const moved = files.filter(f => names.indexOf(f.name) >= 0)
        const at = Math.max(0, Math.min(rest.length, slot))
        const nf = rest.slice(0, at).concat(moved, rest.slice(at))
        files = nf
        Prefs.set("iconOrder", nf.map(f => f.name))
    }
    function overTrash(gx, gy) {
        return Prefs.deskTrash && gx >= trashRect.x && gx <= trashRect.x + trashRect.width && gy >= trashRect.y && gy <= trashRect.y + trashRect.height
    }
    // la carpeta que recibió archivos hace un pulso corto
    signal folderDropped(string name)
    Binding { target: Desk; property: "trashHot"; value: win.dragging && win.overTrash(win.dropPt.x, win.dropPt.y) }
    // la Papelera del dock vive en la pantalla principal
    readonly property bool onMain: win.screenRef === Quickshell.screens[0]
    Binding { target: Desk; property: "dockTrashHot"; when: win.onMain; value: win.dragging && Desk.overDockTrash(win.dropPt.x, win.dropPt.y) }
    function drop(gx, gy) {
        const names = sel.indexOf(dragName) >= 0 ? sel : [dragName]
        if (overTrash(gx, gy)) { trash(names, true); Desk.trashDropped(); return }
        if (onMain && Desk.overDockTrash(gx, gy)) { trash(names, true); Desk.dockTrashDropped(); return }
        const t = hitAt(gx, gy)
        const tf = files.find(f => f.name === t)
        if (tf && tf.dir && names.indexOf(t) < 0) {
            Notifs.run(["sh", "-c", 'd="$1"; shift; r=0; for f; do [ -e "$d/${f##*/}" ] && r=1 || mv -n -- "$f" "$d"/ || r=1; done; exit $r', "mover", path(t)].concat(names.map(path)),
                       ["Movido a " + t, names.length === 1 ? names[0] : names.length + " elementos", "folder-symbolic"],
                       ["No se pudieron mover todos los elementos a " + t, "Ya existe un elemento con ese nombre o no hay espacio suficiente"], () => refresh.restart())
            win.folderDropped(t)
            files = files.filter(f => names.indexOf(f.name) < 0); sel = []
            return
        }
        const cl = cellAt(gx, gy)
        if (cl && !(tf && names.indexOf(t) >= 0 && names.length === 1)) placeAt(names, cl.c, cl.r)
    }
    // recuadro de selección dibujado en el fondo (Desk.band, coordenadas de pantalla)
    Connections {
        target: Desk
        function onBandChanged() {
            const b = Desk.band
            if (!b) return
            const pick = []
            win.files.forEach((f, i) => {
                const x = win.leftX + win.place[i].c * 96, y = win.topY + win.place[i].r * win.cell
                if (x < b.x + b.width && x + 96 > b.x && y < b.y + b.height && y + win.cell - 4 > b.y) pick.push(f.name)
            })
            win.sel = b.add ? Array.from(new Set(win.bandBase.concat(pick))) : pick
        }
        function onBandStarted(add) { win.bandBase = add ? win.sel : []; if (!add) win.sel = [] }
        function onIconKey(key, mods) { win.handleKey(key, mods) }
    }
    property var bandBase: []

    property string dir: ""
    property var files: []           // [{ name, dir: bool }]
    property var sel: []
    property string renaming: ""

    function path(n) { return dir + "/" + n }
    function isSel(n) { return sel.indexOf(n) >= 0 }
    function select(n, add) {
        if (add) sel = isSel(n) ? sel.filter(x => x !== n) : sel.concat([n])
        else sel = [n]
        keys.forceActiveFocus()
    }
    function open(n) { Quickshell.execDetached(["sh", "-c", 'case "$1" in *.desktop) gio launch "$1" || xdg-open "$1";; *) xdg-open "$1";; esac', "abrir", path(n)]) }
    function zipSel() {
        const base = sel.length === 1 ? sel[0].replace(/\.[^.]*$/, "") || sel[0] : "Archivos"
        Notifs.toast("Comprimiendo", base + ".zip en el escritorio", "package-x-generic-symbolic")
        Notifs.run(["sh", "-c", 'cd "$1" && shift && n="$1"; shift; z="$n.zip"; i=2; while [ -e "$z" ]; do z="$n $i.zip"; i=$((i+1)); done; bsdtar -a -cf "$z" -- "$@" || { rm -f -- "$z"; exit 1; }', "zip", dir, base].concat(sel),
                   null, ["No se pudo comprimir", "Comprueba el espacio libre y los permisos de los archivos"])
    }
    function trash(names, dropped) {
        if (!names.length) return
        if (!dropped) flyToTrash(names)
        const gone = names.map(path)
        Notifs.run(["gio", "trash", "--"].concat(gone),
                   ["Movido a la papelera", (names.length === 1 ? names[0] : names.length + " elementos") + " · Ctrl+Z para deshacer", "user-trash-symbolic"],
                   ["No se pudo mover a la papelera", "El archivo puede estar en uso o pertenecer a otro usuario"],
                   ok => { if (ok) lastTrashed = gone; refresh.restart() })
        files = files.filter(f => names.indexOf(f.name) < 0)
        sel = []
    }
    // Supr o el menú: cada ícono vuela en arco hasta la Papelera (la del escritorio o, si no está,
    // la del dock), se achica al entrar y la Papelera da su pulso. Sin papelera a la vista o con las
    // animaciones reducidas, se va sin vuelo
    function flyToTrash(names) {
        const t = Prefs.deskTrash ? Qt.point(trashRect.x + trashRect.width / 2, trashRect.y + 36)
                : onMain && Desk.dockTrash.width > 0 ? Qt.point(Desk.dockTrash.x + Desk.dockTrash.width / 2, Desk.dockTrash.y + Desk.dockTrash.height / 2) : null
        console.warn("VUELO", t, Prefs.calm, Prefs.deskTrash, names, flights.width, flights.height)
        if (!t || Prefs.calm) return
        let n = 0
        for (const name of names.slice(0, 12)) {       // con muchos, basta la docena de adelante
            const i = files.findIndex(f => f.name === name)
            if (i < 0 || !place[i]) continue
            win.flying++
            flight.createObject(flights, { fx: grid.x + place[i].c * 96 + 24, fy: grid.y + place[i].r * cell + 8, tx: t.x - 24, ty: t.y - 24,
                                           delay: n++ * 45, last: name === names[names.length - 1] || n === 12,
                                           ipath: path(name), idir: files[i].dir, iicon: iconFor(files[i]), toDock: !Prefs.deskTrash })
        }
    }
    Component {
        id: flight
        Item {
            id: fl
            property real fx; property real fy; property real tx; property real ty
            property int delay: 0
            property bool last: false
            property bool toDock: false
            property string ipath; property bool idir; property var iicon
            property real p: 0
            width: 48; height: 48
            // x avanza parejo y la altura sigue una parábola: sube un poco y cae en la papelera
            x: fx + (tx - fx) * p
            y: fy + (ty - fy) * p - Math.sin(p * Math.PI) * Math.min(160, 60 + Math.abs(tx - fx) * 0.25)
            scale: 1 - 0.7 * p * p
            rotation: (tx < fx ? -1 : 1) * 18 * p
            opacity: p < 0.85 ? 1 : (1 - p) / 0.15
            FileMini { path: fl.ipath; dir: fl.idir; icon: fl.iicon; size: 48 }
            SequentialAnimation {
                running: true
                PauseAnimation { duration: fl.delay }
                NumberAnimation { target: fl; property: "p"; from: 0; to: 1; duration: 520; easing.type: Easing.InOutCubic }
                ScriptAction { script: { if (fl.last) { if (fl.toDock) Desk.dockTrashDropped(); else Desk.trashDropped() } win.flying--; fl.destroy() } }
            }
        }
    }
    // Ctrl+Z: devuelve al escritorio lo último que se mandó a la papelera
    property var lastTrashed: []
    function undoTrash() {
        if (!lastTrashed.length) return
        Notifs.run(["anura-papelera", "restaurar"].concat(lastTrashed),
                   ["Restaurado", lastTrashed.length === 1 ? lastTrashed[0].split("/").pop() : lastTrashed.length + " elementos", "edit-undo-symbolic"],
                   ["No se pudieron restaurar todos los elementos", "Es posible que algunos elementos sigan en la papelera"], () => refresh.restart())
        lastTrashed = []
        refresh.restart()
    }
    // Ctrl+C y Ctrl+X: para pegarlos en Archivos, en otra carpeta o de vuelta aquí
    function copySel(cut) { Desk.toClipboard(sel.map(path), cut === true) }
    // confirma el renombrado en curso con lo que haya escrito el usuario
    signal commitRename()
    function rename(oldN, newN) {
        renaming = ""
        newN = newN.trim().replace(/\//g, "-")
        if (!newN || newN === oldN) return
        if (files.some(f => f.name === newN)) { Notifs.toast("No se pudo cambiar el nombre", "Ya existe un elemento llamado «" + newN + "» en el escritorio", "dialog-warning-symbolic"); return }
        Notifs.run(["mv", "-n", "--", path(oldN), path(newN)], null, ["No se pudo cambiar el nombre", "El archivo pertenece a otro usuario o el nombre no es válido"], () => refresh.restart())
        // la casilla guardada pasa al nombre nuevo (si no, el ícono saltaba al primer hueco libre)
        const pos = Prefs.iconPos || ({})
        if (pos[oldN]) { const np = Object.assign({}, pos); np[newN] = np[oldN]; delete np[oldN]; Prefs.set("iconPos", np) }
        files = files.map(f => f.name === oldN ? { name: newN, dir: f.dir } : f)
        sel = [newN]
        refresh.restart()
    }
    // acceso directo (.desktop) de una app instalada: su nombre e ícono, no el del archivo
    function appOf(f) { return f.name.endsWith(".desktop") ? DesktopEntries.byId(f.name.slice(0, -8)) : null }
    function labelFor(f) { const a = appOf(f); return a ? a.name : f.name }
    function iconFor(f) {
        if (f.dir) return "folder"
        const a = appOf(f); if (a && a.icon) return a.icon
        return Paths.icon(f.name, f.dir)
    }

    // lista de ~/Escritorio al arrancar y cada vez que inotifywait avisa de un cambio
    // (si inotifywait no está, cada 10 s como respaldo)
    Timer {
        id: refresh; interval: 250
        onTriggered: {
            // a mitad de un arrastre o de un renombrado la lista no se toca: al recrear los íconos el arrastre quedaba
            // trabado, con todo el escritorio atrapando clics, y se perdía lo escrito
            if (lister.running || win.dragging || win.renaming !== "") { restart(); return }
            lister.running = true; trashCheck.running = true
        }
    }
    Timer { interval: 10000; repeat: true; running: !watcher.running; triggeredOnStart: true; onTriggered: refresh.restart() }
    Process {
        id: watcher
        command: ["sh", "-c", 't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files"; mkdir -p "$t"; exec setpriv --pdeathsig KILL inotifywait -m -q -e create,delete,moved_to,moved_from,attrib --format x "$1" "$t"', "vigía", win.dir]
        stdout: SplitParser { onRead: refresh.restart() }
    }
    Process {
        id: trashCheck
        command: ["sh", "-c", 'ls -A "${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files" 2>/dev/null | grep -q .']
        onExited: code => Desk.trashFull = code === 0
    }
    Component.onCompleted: { lister.running = true; trashCheck.running = true }
    // el vigía arranca (o se reinicia) cuando se conoce la carpeta del escritorio
    onDirChanged: { watcher.running = false; if (dir !== "") Qt.callLater(() => watcher.running = true) }
    Process {
        id: lister
        command: ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; mkdir -p "$d"; echo "$d"; cd "$d" && for f in *; do [ -e "$f" ] || continue; if [ -d "$f" ]; then echo "d/$f"; else echo "f/$f"; fi; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").filter(x => x)
                win.dir = l.shift() || ""
                Desk.filesDir = win.dir
                // carpetas primero y después por nombre, sin importar mayúsculas
                const nf = l.map(x => ({ name: x.slice(2), dir: x[0] === "d" }))
                    .sort((a, b) => win.rank(a) - win.rank(b) || (b.dir - a.dir) || a.name.localeCompare(b.name, "es", { sensitivity: "base" }))
                if (JSON.stringify(nf) !== JSON.stringify(win.files)) win.files = nf
                win.sel = win.sel.filter(n => nf.some(f => f.name === n))
                const pp = win.pendingPlace
                if (pp && pp.names.some(n => nf.some(f => f.name === n))) { win.pendingPlace = null; win.placeAt(pp.names, pp.c, pp.r); win.sel = pp.names }
                // carpeta recién creada desde el menú del escritorio: se renombra en el acto
                if (Desk.pendingRename !== "" && nf.some(f => f.name === Desk.pendingRename)) {
                    win.sel = [Desk.pendingRename]; win.renaming = Desk.pendingRename; Desk.pendingRename = ""
                }
            }
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => { if (win.handleKey(e.key, e.modifiers)) e.accepted = true }
    }
    function handleKey(key, mods) {
        if (renaming !== "") return false
        if (key === Qt.Key_Delete) { trash(sel); return true }
        if (key === Qt.Key_Z && (mods & Qt.ControlModifier)) { undoTrash(); return true }
        if (key === Qt.Key_C && (mods & Qt.ControlModifier) && sel.length) { copySel(); return true }
        if (key === Qt.Key_X && (mods & Qt.ControlModifier) && sel.length) { copySel(true); return true }
        if (key === Qt.Key_V && (mods & Qt.ControlModifier)) { Desk.paste(); refresh.restart(); return true }
        if (key === Qt.Key_F5) { refresh.restart(); return true }
        if (key === Qt.Key_F2 && sel.length === 1) { renaming = sel[0]; return true }
        if ((key === Qt.Key_Return || key === Qt.Key_Enter) && sel.length) { sel.forEach(open); return true }
        // Espacio: vista rápida del elegido (otra vez Espacio la cierra)
        if (key === Qt.Key_Space && sel.length === 1) { Overlays.quickLook(dir + "/" + sel[0]); return true }
        if (key === Qt.Key_Escape && sel.length) { sel = []; return true }
        if (key === Qt.Key_A && (mods & Qt.ControlModifier)) { sel = files.map(f => f.name); return true }
        // flechas: mover la selección por la grilla
        const arrows = { [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1], [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0] }
        if (arrows[key] !== undefined && files.length) {
            const cur = sel.length ? files.findIndex(f => f.name === sel[sel.length - 1]) : -1
            sel = [files[cur < 0 ? 0 : neighbor(cur, arrows[key][0], arrows[key][1])].name]; return true
        }
        return false
    }
    // el ícono más cercano hacia ese lado, según dónde se ve cada uno (se pueden acomodar en cualquier casilla)
    function neighbor(cur, dx, dy) {
        const o = place[cur]
        let best = cur, score = Infinity
        place.forEach((p, i) => {
            const ahead = (p.c - o.c) * dx + (p.r - o.r) * dy, side = Math.abs((p.c - o.c) * dy) + Math.abs((p.r - o.r) * dx)
            if (ahead > 0 && ahead + side * 2 < score) { best = i; score = ahead + side * 2 }
        })
        return best
    }

    // marca de «aquí va a quedar» al arrastrar íconos, la misma que con los widgets
    // (no aparece sobre una carpeta: ahí la carpeta se ilumina para recibirlos)
    readonly property point dropPt: (dragging || !Desk.extDrag ? Qt.point(dragD.x + pressAt.x, dragD.y + pressAt.y) : Desk.extDrag)
    readonly property bool incoming: dragging || (Desk.extDrag !== null && onMain)
    readonly property bool overFolder: {
        if (!incoming) return false
        const t = hitAt(dropPt.x, dropPt.y), f = files.find(x => x.name === t)
        return !!(f && f.dir && (!dragging || (sel.indexOf(t) < 0 && t !== dragName)))
    }
    readonly property var dropCell: incoming ? cellAt(dropPt.x, dropPt.y) : null
    readonly property int dropSlot: dropCell ? dropCell.c * rows + dropCell.r : -1
    // al arrastrar: casillas de vidrio alrededor del destino (más tenues cuanto más lejos).
    // Van en una capa aparte que Hyprland desenfoca, bajo los íconos y sobre el fondo.
    PanelWindow {
        id: glassLayer
        screen: win.screenRef
        WlrLayershell.namespace: "anura-desktop"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true; right: true; bottom: true }
        color: "transparent"
        mask: Region {}
        readonly property bool on: win.incoming && win.dropSlot >= 0 && !win.overFolder
        visible: win.visible && (on || cellsBox.opacity > 0.01)
        Item {
            id: cellsBox
            anchors.fill: parent
            opacity: glassLayer.on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            // la grilla rodea al puntero; la casilla destino marca dónde va a quedar.
            // Al soltar, todo queda congelado en la última posición válida mientras se desvanece
            // (antes dropSlot pasaba a -1 y el cuadro de luz salía volando a la esquina (0, 0))
            property point pt: Qt.point(0, 0)
            property int dCol: 0
            property int dRow: 0
            Binding on pt { when: glassLayer.on; value: win.dropPt; restoreMode: Binding.RestoreNone }
            Binding on dCol { when: glassLayer.on; value: Math.floor(win.dropSlot / win.rows); restoreMode: Binding.RestoreNone }
            Binding on dRow { when: glassLayer.on; value: win.dropSlot % win.rows; restoreMode: Binding.RestoreNone }
            readonly property int col: Math.max(0, Math.floor((pt.x - win.leftX) / 96))
            readonly property int row: Math.max(0, Math.min(win.rows - 1, Math.floor((pt.y - win.topY) / win.cell)))
            Repeater {
                model: 49
                DropGhost {
                    required property int index
                    readonly property int dc: index % 7 - 3
                    readonly property int dr: Math.floor(index / 7) - 3
                    readonly property int c: cellsBox.col + dc
                    readonly property int r: cellsBox.row + dr
                    // distancia real (px) del centro de la casilla al puntero: difuminado radial continuo
                    readonly property real far: Math.hypot(win.leftX + c * 96 + 48 - cellsBox.pt.x, win.topY + r * win.cell + win.cell / 2 - cellsBox.pt.y)
                    readonly property real k: Math.max(0, 1 - far / 290)
                    shown: !(c === cellsBox.dCol && r === cellsBox.dRow) && c >= 0 && r >= 0 && r < win.rows && k > 0
                    animate: false
                    fade: k * k
                    visible: opacity > 0.01
                    strength: 0.15 + 0.45 * k
                    x: win.leftX + c * 96 + 4
                    y: win.topY + r * win.cell + 2
                    width: 88; height: win.cell - 8
                    radius: Theme.radiusMd
                }
            }
            DropGhost {
                x: win.leftX + cellsBox.dCol * 96 + 4
                y: win.topY + cellsBox.dRow * win.cell + 2
                width: 88; height: win.cell - 8
                radius: Theme.radiusMd
            }
        }
    }

    // renombrando: un clic fuera del campo (en el escritorio vacío o en otro ícono) confirma el
    // nombre nuevo, como en un explorador de archivos; Escape sigue cancelando
    MouseArea {
        anchors.fill: parent
        enabled: win.renaming !== ""
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: m => { m.accepted = true; win.commitRename() }
    }

    Item { id: flights; anchors.fill: parent; z: 30 }
    Item {
      id: grid
      x: win.leftX; y: win.topY
      width: (win.maxCol + 1) * 96
      height: (win.maxRow + 1) * win.cell
      Repeater {
        model: win.files
        Item {
            id: it
            required property var modelData
            required property int index
            readonly property bool on: win.isSel(modelData.name)
            readonly property bool moving: win.dragging && on && (win.sel.indexOf(win.dragName) >= 0) || (win.dragging && win.dragName === modelData.name)
            readonly property bool target: win.incoming && !(win.dragging && on) && modelData.dir && win.hitAt(win.dropPt.x, win.dropPt.y) === modelData.name
            x: (win.place[index]?.c ?? 0) * 96 + (moving ? win.dragD.x : 0)
            y: (win.place[index]?.r ?? 0) * win.cell + (moving ? win.dragD.y : 0)
            z: moving ? 10 : 0
            opacity: moving ? 0.88 : Desk.cutPaths.length && Desk.cutPaths.indexOf(win.path(modelData.name)) >= 0 ? 0.5 : 1
            // al arrastrar se eleva; la carpeta destino se infla para recibir; al soltar, pulso corto
            property real bump: 1
            scale: (moving ? 1.08 : target ? 1.10 : 1) * bump
            Behavior on scale { SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.005 } }
            SequentialAnimation {
                id: pulse
                NumberAnimation { target: it; property: "bump"; to: 1.14; duration: Motion.press; easing.type: Easing.OutQuad }
                NumberAnimation { target: it; property: "bump"; to: 1; duration: Motion.release; easing.type: Easing.OutBack }
            }
            Connections { target: win; function onFolderDropped(name) { if (name === it.modelData.name) pulse.restart() } }
            // al soltar o reacomodar, el ícono vuela a su lugar en vez de aparecer de golpe
            Behavior on x { enabled: !it.moving; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !it.moving; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
            width: 96; height: win.cell - 4

            Rectangle {
                anchors.fill: parent
                radius: 18
                // al arrastrar, el ícono lleva un marco de luz claro (como las casillas), no el morado de selección
                color: it.moving ? Theme.deskHover : it.on || it.target ? Qt.alpha(Theme.accentPurple, 0.28) : (hov.hovered ? Theme.deskHover : "transparent")
                border.width: it.on || it.target || hov.hovered ? 1 : 0
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                border.color: it.moving ? Qt.alpha(Theme.deskText, 0.6) : it.on ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.deskEdge
            }
            FileMini {
                anchors.horizontalCenter: parent.horizontalCenter
                // hover: el ícono sube 2 px (elevación suave)
                y: hov.hovered && !win.dragging ? 6 : 8
                Behavior on y { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                path: win.path(it.modelData.name); dir: it.modelData.dir
                icon: win.iconFor(it.modelData)
                size: 48
            }
            DeskLabel {
                visible: win.renaming !== it.modelData.name
                x: 4; y: 60; width: parent.width - 8
                text: win.labelFor(it.modelData)
                selected: it.on
                // nombre completo al pasar el mouse o al seleccionar; si no, dos líneas
                lines: hov.hovered || it.on ? 5 : 2
                z: hov.hovered || it.on ? 5 : 0
                deskX: win.leftX + it.x + x; deskY: win.topY + it.y + y
            }
            Rectangle {
                visible: win.renaming === it.modelData.name
                x: 2; y: 58; width: parent.width - 4; height: 24; radius: 6
                color: Theme.menuSmoke
                border.width: 1; border.color: Theme.accentPurple
                TextInput {
                    id: ed
                    anchors.fill: parent; anchors.margins: 4
                    color: Theme.textPrimary
                    font.family: Theme.fontUi; font.pixelSize: Theme.labelSize + 1
                    horizontalAlignment: TextInput.AlignHCenter
                    clip: true
                    selectByMouse: true
                    onVisibleChanged: if (visible) { text = it.modelData.name; forceActiveFocus(); const dot = text.lastIndexOf("."); select(0, it.modelData.dir || dot <= 0 ? text.length : dot) }
                    Keys.onReturnPressed: win.rename(it.modelData.name, text)
                    Keys.onEnterPressed: win.rename(it.modelData.name, text)
                    Keys.onEscapePressed: { win.renaming = ""; keys.forceActiveFocus() }
                    onActiveFocusChanged: if (!activeFocus && win.renaming === it.modelData.name) win.rename(it.modelData.name, text)
                    Connections {
                        target: win
                        function onCommitRename() { if (win.renaming === it.modelData.name) { win.rename(it.modelData.name, ed.text); keys.forceActiveFocus() } }
                    }
                }
            }

            HoverHandler { id: hov }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                // Coordenadas de la ventana (fija), no del ícono: el ícono se mueve con el puntero y
                // medir contra sí mismo hacía que temblara y saltara («caótico»).
                onPressed: m => { win.handed = false; win.pressAt = mapToItem(full, m.x, m.y); Hyprland.refreshToplevels() }
                onPositionChanged: m => {
                    if (!(m.buttons & Qt.LeftButton) || win.renaming !== "" || win.handed) return
                    const g = mapToItem(full, m.x, m.y)
                    const d = Qt.point(g.x - win.pressAt.x, g.y - win.pressAt.y)
                    if (!win.dragging && Math.abs(d.x) + Math.abs(d.y) > 8) {
                        if (!it.on) win.select(it.modelData.name, false)
                        win.dragName = it.modelData.name; win.dragging = true; win.readWindows()
                    }
                    if (!win.dragging) return
                    if (win.overWindow(g)) { win.handOver(); return }
                    win.dragD = d
                }
                onReleased: m => {
                    if (!win.dragging) return
                    // primero se termina el arrastre: drop() cambia la lista y este ícono se recrea
                    // (después de eso «win» ya no existe aquí y el arrastre quedaba trabado)
                    const w = win, at = Qt.point(w.pressAt.x + w.dragD.x, w.pressAt.y + w.dragD.y)
                    w.dragging = false; w.dragD = Qt.point(0, 0)
                    w.drop(at.x, at.y)
                }
                onCanceled: { win.dragging = false; win.dragD = Qt.point(0, 0) }
                onClicked: m => {
                    if (m.button === Qt.RightButton) {
                        if (!it.on) win.select(it.modelData.name, false)
                        ctx.at = Qt.point(win.leftX + it.x + m.x, win.topY + it.y + m.y)
                        cm.current = -1
                        ctx.visible = true
                    } else if (m.modifiers & Qt.ShiftModifier && win.sel.length) {
                        // Mayús: rango desde el último seleccionado
                        const a = win.files.findIndex(f => f.name === win.sel[win.sel.length - 1]), b = it.index
                        win.sel = win.files.slice(Math.min(a, b), Math.max(a, b) + 1).map(f => f.name); keys.forceActiveFocus()
                    } else win.select(it.modelData.name, m.modifiers & Qt.ControlModifier)
                }
                onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.open(it.modelData.name) }
            }
        }
      }
    }
    property point pressAt: Qt.point(0, 0)

    // menú de un ícono
    PopupWindow {
        id: ctx
        property point at: Qt.point(0, 0)
        anchor.window: win
        grabFocus: true          // un clic afuera o Esc lo cierran
        anchor.rect.x: at.x
        anchor.rect.y: at.y
        implicitWidth: 260
        implicitHeight: cm.implicitHeight + Theme.space2 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent
            elevated: true
            tint: Theme.menuSmoke
            borderColor: Theme.menuBorder
            radius: Theme.radiusLg
            MenuRows {
                id: cm
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                onChosen: ctx.visible = false
                Keys.onEscapePressed: ctx.visible = false
                items: {
                    const n = win.sel.length, one = n === 1 ? win.sel[0] : ""
                    const isDir = win.files.some(f => f.dir && win.sel.indexOf(f.name) >= 0)
                    const ext = one.includes(".") ? one.split(".").pop().toLowerCase() : ""
                    const kinds = win.sel.map(x => Paths.icon(x, false))
                    const media = !isDir && n > 0 && kinds.every(k => k === kinds[0]) && ["image-x-generic", "video-x-generic", "audio-x-generic"].indexOf(kinds[0]) >= 0 && !win.sel.some(x => /\.svg$/i.test(x))
                    const pic = ["png", "jpg", "jpeg", "jfif", "webp", "avif", "bmp"].includes(ext)
                    const packed = ["zip", "tar", "gz", "xz", "7z", "rar", "zst"].includes(ext)
                    return [
                        { t: n > 1 ? "Abrir los " + n : "Abrir", i: "document-open-symbolic", k: "Enter", a: () => win.sel.forEach(win.open) },
                        one && { t: "Vista rápida", i: "view-reveal-symbolic", k: "Espacio", a: () => Overlays.quickLook(win.path(one)) },
                        pic && { t: "Usar como fondo de pantalla", i: "preferences-desktop-wallpaper-symbolic", a: () => Wallpaper.pick(win.path(one)) },
                        packed && { t: "Extraer aquí", i: "package-x-generic-symbolic", a: () => Quickshell.execDetached(["anura-extraer", win.path(one)]) },
                        { sep: true },
                        { t: "Cortar", i: "edit-cut-symbolic", k: "Ctrl+X", a: () => win.copySel(true) },
                        { t: "Copiar", i: "edit-copy-symbolic", k: "Ctrl+C", a: () => win.copySel() },
                        { t: "Duplicar", i: "edit-copy-symbolic", a: () => Notifs.run(["sh", "-c", 'r=0; for f; do d=${f%/*}; n=${f##*/}; e=; [ -d "$f" ] || case "$n" in ?*.*) e=".${n##*.}"; n=${n%.*};; esac; t="$d/$n (copia)$e"; i=2; while [ -e "$t" ]; do t="$d/$n (copia $i)$e"; i=$((i+1)); done; cp -a -- "$f" "$t" || r=1; done; exit $r', "duplicar"].concat(win.sel.map(win.path)),
                              null, ["No se pudo duplicar", "Comprueba el espacio libre y los permisos"]) },
                        one && { t: "Renombrar", i: "document-edit-symbolic", k: "F2", a: () => win.renaming = one },
                        { sep: true },
                        one && !isDir && { t: "Compartir con el celular", i: "phone-symbolic", a: () => Overlays.share(win.path(one)) },
                        media && { t: "Convertir o reducir tamaño", i: "document-save-as-symbolic", a: () => Overlays.convert(win.sel.map(win.path)) },
                        { t: "Comprimir en .zip", i: "package-x-generic-symbolic", a: () => win.zipSel() },
                        { sep: true },
                        { t: "Mostrar en Archivos", i: "folder-open-symbolic", a: () => Quickshell.execDetached(["thunar", win.dir]) },
                        { t: "Copiar ruta", i: "edit-copy-symbolic", a: () => Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "copiar", win.sel.map(win.path).join("\n")]) },
                        one && { t: "Propiedades", i: "document-properties-symbolic", a: () => Quickshell.execDetached(["sh", "-c", 'dbus-send --session --print-reply --dest=org.xfce.FileManager /org/xfce/FileManager org.xfce.FileManager.DisplayFileProperties string:"$2" string:"" string:"" >/dev/null 2>&1 || thunar "$(dirname "$1")"', "prop", win.path(win.sel[0]), Paths.url(win.path(win.sel[0]))]) },
                        { sep: true },
                        { t: n > 1 ? "Mover los " + n + " a la papelera" : "Mover a la papelera", i: "user-trash-symbolic", k: "Supr", danger: true, a: () => win.trash(win.sel) }
                    ].filter(m => m)
                }
            }
        }
    }
    LayerKeys { id: layerKeys }
}
