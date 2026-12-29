pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Coordinador de overlays: solo uno abierto a la vez.
//   "" | "launcher" | "ribbit-capsule" | "ribbit-panel" | "ribbit-welcome" | "network" | "volume"
//   | "notifications" | "power" | "clipboard" | "control" | "dashboard" | "session"
Singleton {
    id: root

    property string active: ""
    property string typed: ""        // texto con el que se abre el menú Inicio (los ejemplos de Personalizar)
    signal appRequested(string name, string page)   // ventanas Personalizar / Store
    function app(name, page) { close(); appRequested(name, page ?? "") }
    // Pasa una ventana adelante (selector de Hyprland). Mientras un panel tiene el teclado Hyprland ignora el pedido, y
    // al cerrarse le devuelve el foco a la ventana de antes: se repite cuando el panel ya lo soltó. Enfocar una
    // flotante no la sube, así que además se trae arriba, pero solo cuando ya es la activa.
    property string _front: ""
    property string _frontKey: ""         // dirección o título, para saber si ya llegó
    property var winSizes: ({})      // tamaño de diseño con el que se abrió cada ventana del shell por última vez
    function front(selector, key) {
        _front = selector; _frontKey = key; again.left = 12
        Hyprland.dispatch("hl.dsp.focus({ window = '" + selector + "' })")
        again.restart()
    }
    Timer {
        id: again
        property int left: 0
        interval: 90
        onTriggered: {
            if (root.active !== "" || left-- <= 0) return
            const a = Hyprland.activeToplevel
            if (a && (a.address === root._frontKey || a.title === root._frontKey)) { Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = 'top', window = '" + root._front + "' })"); return }
            Hyprland.dispatch("hl.dsp.focus({ window = '" + root._front + "' })")
            restart()
        }
    }
    signal captureRequested()          // modules/capture congela la pantalla y se abre
    function capture() { close(); captureRequested() }

    function open(name) { active = name }
    function close() { active = "" }
    // al terminar la bienvenida, Ribbit se presenta una sola vez justo encima, sin que se vea el escritorio
    property bool ribbitMet: true        // la escribe shell.qml
    property bool setupEnding: false     // último paso de la bienvenida: Ribbit se va preparando
    // vista rápida: el archivo que se muestra (Espacio en el escritorio, «Vista rápida» en Archivos)
    property string lookPath: ""
    function quickLook(path) { close(); lookPath = path; open("quicklook") }
    // un archivo al celular por QR
    // la cuenta queda cerrada unos minutos tras varias contraseñas erradas; PAM lo dice en dos partes y se veía
    // solo «(10 minutes left to unlock)»
    function authNote(m) {
        if (!/lock|bloquead|minut/i.test(m)) return m
        const n = (m.match(/\d+(?=\s*min)/i) ?? ["10"])[0]
        return "Demasiados intentos. Vuelve a intentarlo en " + n + (n === "1" ? " minuto" : " minutos")
    }
    property string sharePath: ""
    function share(path) { close(); sharePath = path; open("share") }
    // clic derecho › Convertir o achicar: los archivos elegidos
    property var convertFiles: []
    function convert(files) { close(); convertFiles = files; open("convert") }
    property int netTab: 0      // pestaña del panel de Red: 0 Wi-Fi, 1 Bluetooth
    function network(tab) {
        if (active === "network" && netTab !== tab) { netTab = tab; return }
        netTab = tab; toggle("network")
    }
    property int dashTab: 0     // pestaña con la que se abre el panel (los aros de la barra abren Rendimiento)
    function toggle(name) { active = (active === name ? "" : name) }
    function isOpen(name) { return active === name }
}
