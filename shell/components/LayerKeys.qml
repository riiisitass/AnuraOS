import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland

// Teclado de una capa del shell que se queda a la vista (fondo, íconos, widgets, recortes fijados): lo toma al
// hacerle clic y lo suelta cuando pasa a otra parte. Con OnDemand fijo, Hyprland (follow_mouse = 2) se lo daba con
// solo pasar el mouse por encima, y un clic en la ventana que ya era la activa no se lo devolvía: no se podía
// escribir en el navegador, la Tienda ni Personalizar. Uso:
//   WlrLayershell.keyboardFocus: keys.mode
//   LayerKeys { id: keys }          // encima de todo: ve cada clic y lo deja pasar
MouseArea {
    id: root
    property int mode: WlrKeyboardFocus.None
    readonly property bool has: Window.active

    // Un clic en la ventana activa le devuelve el teclado: Hyprland solo lo hace al cambiar de ventana. Se registra
    // desde aquí y no en hypr/keybinds.lua, que está en la carpeta del usuario y las actualizaciones no la tocan.
    // Solo actúa si una capa lo tomó antes (ANURA_TECLAS); el resto del tiempo, también jugando, el clic pasa de largo.
    readonly property string giveBack: `function()
        ANURA_TECLAS = true
        if ANURA_CLIC then return end
        ANURA_CLIC = true
        for _, b in ipairs({ "mouse:272", "mouse:273" }) do
            hl.bind(b, function()
                if not ANURA_TECLAS then return end
                local w, p = hl.get_active_window(), hl.get_cursor_pos()
                if not w or not p or p.x < w.at.x or p.y < w.at.y or p.x >= w.at.x + w.size.x or p.y >= w.at.y + w.size.y then return end
                ANURA_TECLAS = false
                hl.dispatch(hl.dsp.focus({ window = w }))
            end, { non_consuming = true })
        end
    end`.replace(/\n\s*/g, " ")

    // Exclusive un instante, porque OnDemand no recibe el teclado hasta que el mouse se mueve; después queda a pedido
    function take() {
        Hyprland.dispatch(giveBack)
        if (has && mode !== WlrKeyboardFocus.None) return
        mode = WlrKeyboardFocus.Exclusive
        soften.restart()
    }

    anchors.fill: parent
    z: 1000
    acceptedButtons: Qt.AllButtons
    onPressed: m => { take(); m.accepted = false }
    onHasChanged: if (!has && !soften.running) mode = WlrKeyboardFocus.None
    Timer { id: soften; interval: 120; onTriggered: { root.mode = WlrKeyboardFocus.OnDemand; check.restart() } }
    // si no llegó a recibirlo (un panel lo tenía), no queda a la espera
    Timer { id: check; interval: 400; onTriggered: if (!root.has) root.mode = WlrKeyboardFocus.None }
}
