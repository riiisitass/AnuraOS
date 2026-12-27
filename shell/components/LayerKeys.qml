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
    // Si la capa todavía no terminó de recibirlo, Hyprland ignora el pedido: se repite hasta que lo suelte. Si el clic
    // cerró la ventana, se deja de pedir: Hyprland mostraba un error en pantalla por enfocar una que ya no está.
    readonly property string who: "k" + Math.random().toString(36).slice(2)
    readonly property string giveBack: `function()
        ANURA_TECLAS = "${who}"
        if ANURA_CLIC3 then return end
        ANURA_CLIC3 = true
        for _, b in ipairs({ "mouse:272", "mouse:273" }) do
            hl.bind(b, function()
                local w, p, de = hl.get_active_window(), hl.get_cursor_pos(), ANURA_TECLAS
                if not de or not w or not p or p.x < w.at.x or p.y < w.at.y or p.x >= w.at.x + w.size.x or p.y >= w.at.y + w.size.y then return end
                local veces, dir = 0, w.address
                local function pide()
                    local n = hl.get_active_window()
                    if ANURA_TECLAS ~= de or veces > 8 or not n or n.address ~= dir then return end
                    veces = veces + 1
                    hl.dispatch(hl.dsp.focus({ window = n }))
                    hl.timer(pide, { timeout = 250, type = "oneshot" })
                end
                pide()
            end, { non_consuming = true })
        end
    end`.replace(/\n\s*/g, " ")

    // ya no lo tiene: se avisa solo si nadie más lo tomó después
    onModeChanged: if (mode === WlrKeyboardFocus.None) Hyprland.dispatch(`function() if ANURA_TECLAS == "${who}" then ANURA_TECLAS = false end end`)

    // OnDemand no recibe el teclado hasta que el mouse se mueve sobre la capa: se «mueve» a donde ya está hasta que llega
    // (de 1 a 3 s en una máquina virtual cargada). Con Exclusive también llegaba, pero mientras tanto Hyprland le quita el
    // mouse a las ventanas: un clic rápido en otra parte se perdía.
    function take() {
        Hyprland.dispatch(giveBack)
        if (has && mode !== WlrKeyboardFocus.None) return
        mode = WlrKeyboardFocus.OnDemand
        nudge.left = 40
        nudge.restart()
    }

    anchors.fill: parent
    z: 1000
    acceptedButtons: Qt.AllButtons
    onPressed: m => { take(); m.accepted = false }
    onHasChanged: { nudge.stop(); if (!has) mode = WlrKeyboardFocus.None }
    Timer {
        id: nudge
        property int left: 0
        interval: 75; repeat: true
        onTriggered: {
            // no llegó (un panel lo tenía o el mouse ya está en otra parte): no queda a la espera
            if (left-- <= 0) { stop(); root.mode = WlrKeyboardFocus.None; return }
            Hyprland.dispatch("function() local p = hl.get_cursor_pos() if p then hl.dispatch(hl.dsp.cursor.move({ x = p.x, y = p.y })) end end")
        }
    }
}
