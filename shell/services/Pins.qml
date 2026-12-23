pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Apps fijadas en el dock por el usuario (ids de DesktopEntry).
// Se guardan en ~/.local/state/anura/dock.json.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura"
    property var ids: []

    function has(id) { return ids.indexOf(id) >= 0 }
    function pin(id) { if (!has(id)) { ids = ids.concat([id]); save() } }
    function unpin(id) { ids = ids.filter(x => x !== id); save() }
    function toggle(id) { has(id) ? unpin(id) : pin(id) }
    // apps que agrega al dock cada perfil de uso (bienvenida y Personalizar › Perfil); al cambiar de perfil
    // salen las del anterior y lo que fijó el usuario se queda
    readonly property var byProfile: ({ trabajo: [], gaming: ["heroic", "net.lutris.Lutris"],
                                        completo: ["org.gnome.TextEditor", "org.gnome.Calculator", "heroic"] })
    readonly property var profileText: ({ trabajo: "El dock queda simple: navegador, archivos, terminal, juegos y tienda.",
                                          gaming: "Agrega Heroic y Lutris al dock, junto a Steam.",
                                          completo: "Agrega al dock el editor de texto, la calculadora y Heroic." })
    function applyProfile(p, old) {
        const add = byProfile[p] || [], out = (byProfile[old] || []).filter(x => add.indexOf(x) < 0)
        const next = ids.filter(x => out.indexOf(x) < 0)
        ids = next.concat(add.filter(x => next.indexOf(x) < 0)); save()
    }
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
