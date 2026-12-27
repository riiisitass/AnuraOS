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
    // orden de todas las apps del dock (de fábrica y fijadas) y las de fábrica que el usuario quitó
    property var order: []
    property var hidden: []
    function setOrder(list) { order = list; save() }
    function hide(id) { if (hidden.indexOf(id) < 0) { hidden = hidden.concat([id]); save() } }
    readonly property bool custom: order.length > 0 || hidden.length > 0
    function reset() { order = []; hidden = []; save() }
    // las que no están en el orden guardado (recién fijadas) van al final
    function arrange(apps) {
        const at = a => { const i = order.indexOf(a.id); return i < 0 ? 1000 : i }
        return apps.filter(a => hidden.indexOf(a.id) < 0).map((a, i) => ({ a: a, i: i })).sort((x, y) => at(x.a) - at(y.a) || x.i - y.i).map(x => x.a)
    }

    function has(id) { return ids.indexOf(id) >= 0 }
    function pin(id) { if (!has(id)) { ids = ids.concat([id]); save() } }
    function unpin(id) { ids = ids.filter(x => x !== id); save() }
    function toggle(id) { has(id) ? unpin(id) : pin(id) }
    // apps que agrega al dock cada perfil de uso (bienvenida y Personalizar › Perfil); al cambiar de perfil
    // salen las del anterior y lo que fijó el usuario se queda
    readonly property var byProfile: ({ trabajo: [], gaming: ["heroic", "net.lutris.Lutris"],
                                        completo: ["org.gnome.TextEditor", "org.gnome.Calculator", "heroic"] })
    readonly property var profileText: ({ trabajo: "El dock queda simple: navegador, archivos, terminal, juegos y tienda.",
                                          gaming: "Agrega al dock Heroic y Lutris, junto a Steam, para tener tus juegos a mano.",
                                          completo: "Agrega al dock el editor de texto, la calculadora y Heroic." })
    function applyProfile(p, old) {
        const add = byProfile[p] || [], out = (byProfile[old] || []).filter(x => add.indexOf(x) < 0)
        const next = ids.filter(x => out.indexOf(x) < 0)
        ids = next.concat(add.filter(x => next.indexOf(x) < 0)); save()
    }

    function save() {
        Quickshell.execDetached(["mkdir", "-p", dir])
        file.setText(JSON.stringify({ pinned: ids, order: order, hidden: hidden }, null, 2) + "\n")
    }

    FileView {
        id: file
        path: root.dir + "/dock.json"
        printErrors: false
        onLoaded: {
            try { const j = JSON.parse(text()); root.ids = j.pinned || []; root.order = j.order || []; root.hidden = j.hidden || [] } catch (e) { root.ids = [] }
        }
    }
}
