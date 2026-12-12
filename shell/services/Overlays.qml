pragma Singleton
import QtQuick
import Quickshell

// Coordinador de overlays: solo uno abierto a la vez.
//   "" | "launcher" | "ribbit-capsule" | "ribbit-panel" | "ribbit-welcome" | "network" | "volume"
//   | "notifications" | "power" | "clipboard" | "control" | "dashboard" | "session"
Singleton {
    id: root

    property string active: ""

    function open(name) { active = name }
    function close() { active = "" }
    function toggle(name) { active = (active === name ? "" : name) }
    function isOpen(name) { return active === name }
}
