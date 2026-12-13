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
    property int dashTab: 0     // pestaña con la que se abre el panel (los aros de la barra abren Rendimiento)
    function toggle(name) { active = (active === name ? "" : name) }
    function isOpen(name) { return active === name }
}
