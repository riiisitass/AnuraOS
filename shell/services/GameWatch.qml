pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "."

// Modo Juego automático: cuando un juego (Steam, Proton, Wine, gamescope, Lutris/Heroic) pasa a
// pantalla completa, apaga animaciones y desenfoque; al salir, los devuelve.
// Escucha el evento «fullscreen» de Hyprland (sin sondeo). Si el usuario activó Modo Juego a mano, no se toca.
Singleton {
    id: root
    property bool _auto: false
    readonly property var gameRe: /^steam_app_|^gamescope|\.exe$|^wine|^proton|^steam_proton|^lutris-game|^heroic-game|^minecraft|^retroarch|(^|\.)(rpcs3|dolphin-emu|pcsx2|ppsspp|duckstation|ryujinx|cemu|xemu|melonds|azahar|citra|shadps4|flycast|mgba)/i

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            // al cerrar una ventana: si ya no queda ningún programa de Windows abierto, cierra el
            // wineserver que quedó huérfano (si no, el juego a veces no vuelve a abrir)
            if (ev.name === "closewindow") {
                Quickshell.execDetached(["sh", "-c", "sleep 5; pgrep -x wineserver >/dev/null || exit 0; pgrep -fi '\\.exe( |$)' >/dev/null || pkill -x wineserver"])
                return
            }
            if (!Prefs.autoGameMode || ev.name !== "fullscreen") return
            if (ev.data === "1") check.running = true
            else if (root._auto) { root._auto = false; SystemStatus.setGameMode(false) }
        }
    }
    Process {
        id: check
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let c = ""
                try { c = JSON.parse(text).class || "" } catch (e) {}
                if (root.gameRe.test(c) && !SystemStatus.gameMode) {
                    root._auto = true; SystemStatus.setGameMode(true)
                    Notifs.toast("Modo Juego", "Animaciones y desenfoque en pausa mientras juegas", "input-gaming-symbolic")
                }
            }
        }
    }
}
