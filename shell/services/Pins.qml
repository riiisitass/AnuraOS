pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Apps fijadas en el dock por el usuario (ids de DesktopEntry).
// Se guardan en ~/.local/state/ranitax-v2/dock.json.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ranitax-v2"
    property var ids: []

    function has(id) { return ids.indexOf(id) >= 0 }
    function pin(id) { if (!has(id)) { ids = ids.concat([id]); save() } }
    function unpin(id) { ids = ids.filter(x => x !== id); save() }
    function toggle(id) { has(id) ? unpin(id) : pin(id) }
    // cambiar el orden en el dock: d = -1 (izquierda) o 1 (derecha)
    function shift(id, d) {
        const i = ids.indexOf(id), j = i + d
        if (i < 0 || j < 0 || j >= ids.length) return
        const a = ids.slice(); a[i] = a[j]; a[j] = id; ids = a; save()
    }

    function save() {
        Quickshell.execDetached(["mkdir", "-p", dir])
        file.setText(JSON.stringify({ pinned: ids }, null, 2) + "\n")
    }

    FileView {
        id: file
        path: root.dir + "/dock.json"
        printErrors: false
        onLoaded: {
            try { root.ids = JSON.parse(text()).pinned || [] } catch (e) { root.ids = [] }
        }
    }
}
