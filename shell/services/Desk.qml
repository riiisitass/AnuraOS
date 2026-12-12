pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Estado del escritorio: widgets activos con su posición, tareas, notas y
// si la isla muestra el reloj. Se guarda en ~/.local/state/ranitax-v2/desk.json.
Singleton {
    id: root

    readonly property var catalog: [
        { id: "clock",    name: "Reloj",       w: 340, h: 170 },
        { id: "weather",  name: "Clima",       w: 280, h: 170 },
        { id: "music",    name: "Música",      w: 380, h: 120 },
        { id: "perf",     name: "Rendimiento", w: 300, h: 170 },
        { id: "calendar", name: "Calendario",  w: 300, h: 300 },
        { id: "notes",    name: "Notas",       w: 300, h: 220 },
        { id: "pomodoro", name: "Pomodoro",    w: 300, h: 340 },
        { id: "tasks",    name: "Tareas",      w: 340, h: 360 }
    ]
    property var widgets: []            // [{ id, x, y }]
    property var tasks: []              // [{ text, done }]
    property string notes: ""
    property bool hideIslandClock: false
    property point menuAt: Qt.point(0, 0)    // dónde se abrió el menú del escritorio

    // Grilla de acomodo (Frame 16): paso de 162 px; los widgets se pegan a ella
    readonly property int step: 162
    readonly property point origin: Qt.point(40, 72)
    property var drag: null                  // { id, x, y, w, h } mientras se arrastra
    function snap(x, y) {
        return Qt.point(origin.x + Math.round((x - origin.x) / step) * step,
                        origin.y + Math.round((y - origin.y) / step) * step)
    }

    function has(id) { return widgets.some(w => w.id === id) }
    function info(id) { return catalog.find(c => c.id === id) }
    function toggle(id) {
        if (has(id)) widgets = widgets.filter(w => w.id !== id)
        else {
            const n = widgets.length
            widgets = widgets.concat([{ id: id, x: 80 + (n % 4) * 360, y: 120 + Math.floor(n / 4) * 360 }])
        }
        save()
    }
    // Distribución de widgets (Personalizar › Estilos): reacomoda los actuales
    // en columna a la izquierda, a la derecha, en grilla, o los deja como están.
    function arrange(mode) {
        if (mode === "clean" || widgets.length === 0) return
        const W = Quickshell.screens[0]?.width ?? 1920
        let x = 40, y = 72, col = 0
        widgets = widgets.map((w, i) => {
            const c = info(w.id) ?? { w: 300, h: 200 }
            let p
            if (mode === "dashboard") {
                p = { x: 40 + (i % 3) * (360 + 24), y: 72 + Math.floor(i / 3) * (380 + 24) }
            } else {
                if (y + c.h > 1000) { y = 72; col++ }
                const px = mode === "izquierda" ? 40 + col * 380 : W - 40 - c.w - col * 380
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
    function removeTask(i) { tasks = tasks.filter((t, j) => j !== i); save() }
    function setNotes(t) { notes = t; saveLater.restart() }
    function setHideIslandClock(v) { hideIslandClock = v; save() }

    readonly property string path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ranitax-v2/desk.json"
    property bool _loaded: false
    function save() {
        if (!_loaded) return
        file.setText(JSON.stringify({ widgets: widgets, tasks: tasks, notes: notes, hideIslandClock: hideIslandClock }, null, 1))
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
            } catch (e) {}
            root._loaded = true
        }
        onLoadFailed: {
            root._loaded = true
            Quickshell.execDetached(["mkdir", "-p", root.path.replace(/\/[^\/]*$/, "")])
        }
    }
}
