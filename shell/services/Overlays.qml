pragma Singleton
import QtQuick
import Quickshell

// Coordinador de overlays: solo uno abierto a la vez.
//   "" | "launcher" | "ribbit-capsule" | "ribbit-panel" | "ribbit-welcome" | "network" | "volume"
//   | "notifications" | "power" | "clipboard" | "control" | "dashboard" | "session"
Singleton {
    id: root

    property string active: ""
    signal appRequested(string name, string page)   // ventanas Personalizar / Store
    function app(name, page) { close(); appRequested(name, page ?? "") }
    signal captureRequested()          // modules/capture congela la pantalla y se abre
    function capture() { close(); captureRequested() }

    function open(name) { active = name }
    function close() { active = "" }
    // vista rápida: el archivo que se muestra (Espacio en el escritorio, «Vista rápida» en Archivos)
    property string lookPath: ""
    function quickLook(path) { close(); lookPath = path; open("quicklook") }
    // un archivo al celular por QR
    // la cuenta queda cerrada unos minutos tras varias contraseñas erradas; PAM lo dice en dos partes y se veía
    // solo «(10 minutes left to unlock)»
    function authNote(m) {
        if (!/lock|bloquead|minut/i.test(m)) return m
        const n = (m.match(/\d+(?=\s*min)/i) ?? ["10"])[0]
        return "Demasiados intentos. Vuelve a probar en " + n + (n === "1" ? " minuto" : " minutos")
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
