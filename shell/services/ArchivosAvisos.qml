pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Archivos (Thunar): con varias copias seguidas, la ventana «Progreso de las operaciones» quedaba delante del
// aviso de conflicto o de error y parecía colgada (sus botones no respondían: el aviso esperaba respuesta
// detrás). Las reglas fijas de Hyprland no sirven porque Thunar pone el título después de mostrar la
// ventana, así que aquí, mientras haya un aviso de Thunar junto al progreso, el aviso queda arriba y
// con el foco. Solo eventos de Hyprland, sin sondeo.
Singleton {
    id: root
    readonly property string progress: "Progreso de las operaciones de archivo"
    // títulos de los avisos de Thunar (en inglés por si el sistema no está en español); el de error no tiene
    readonly property var dialog: /^(Confirmar para reemplazar archivos|Atención|Confirm to replace files|Attention|)$/

    Connections {
        target: Hyprland
        // al abrirse un aviso, o al tocar el progreso con un aviso abierto
        function onRawEvent(ev) {
            if (ev.name === "openwindow" || ev.name === "windowtitlev2" || ev.name === "activewindowv2") {
                Hyprland.refreshToplevels()
                look.restart()
            }
        }
    }
    Timer {
        id: look
        interval: 150
        onTriggered: {
            const all = Hyprland.toplevels.values.filter(t => t.lastIpcObject && t.lastIpcObject.class === "Thunar" && t.workspace)
            const p = all.find(t => t.title === root.progress)
            if (!p) return
            const d = all.find(t => t !== p && root.dialog.test(t.title || "") && t.workspace.id === p.workspace.id)
            if (!d) return
            const sel = "address:0x" + d.address
            // el foco solo no basta: Hyprland no sube la ventana enfocada si no se hizo clic en ella
            Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = 'top', window = '" + sel + "' })")
            if (Hyprland.activeToplevel !== d) Hyprland.dispatch("hl.dsp.focus({ window = '" + sel + "' })")
        }
    }
}
