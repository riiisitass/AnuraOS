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
    // Si la capa todavía no terminó de recibirlo, Hyprland ignora el pedido: se repite hasta que lo suelte.
    readonly property string who: "k" + Math.random().toString(36).slice(2)
    readonly property string giveBack: `function()
        ANURA_TECLAS = "${who}"
        if ANURA_CLIC2 then return end
        ANURA_CLIC2 = true
        for _, b in ipairs({ "mouse:272", "mouse:273" }) do
            hl.bind(b, function()
                local w, p, de = hl.get_active_window(), hl.get_cursor_pos(), ANURA_TECLAS
                if not de or not w or not p or p.x < w.at.x or p.y < w.at.y or p.x >= w.at.x + w.size.x or p.y >= w.at.y + w.size.y then return end
                local veces = 0
                local function pide()
                    if ANURA_TECLAS ~= de or veces > 8 then return end
                    veces = veces + 1
                    hl.dispatch(hl.dsp.focus({ window = w }))
                    hl.timer(pide, { timeout = 250, type = "oneshot" })
                end
                pide()
            end, { non_consuming = true })
        end
    end`.replace(/\n\s*/g, " ")

    // ya no lo tiene: se avisa solo si nadie más lo tomó después
    onModeChanged: if (mode === WlrKeyboardFocus.None) Hyprland.dispatch(`function() if ANURA_TECLAS == "${who}" then ANURA_TECLAS = false end end`)

    // Exclusive hasta que llega, porque OnDemand no recibe el teclado hasta que el mouse se mueve; después queda a pedido.
    // Se espera a tenerlo y no un tiempo fijo: con 120 ms, un equipo lento lo soltaba antes de recibirlo y en el
    // escritorio no andaban Espacio, F2, Supr ni las flechas (tarda 600-850 ms en una máquina virtual)
    function take() {
        Hyprland.dispatch(giveBack)
        if (has && mode !== WlrKeyboardFocus.None) return
        mode = WlrKeyboardFocus.Exclusive
        give.restart()
    }

    anchors.fill: parent
    z: 1000
    acceptedButtons: Qt.AllButtons
    onPressed: m => { take(); m.accepted = false }
    onHasChanged: {
        if (has) { if (give.running) { give.stop(); soften.restart() } }
        else if (!soften.running && !give.running) mode = WlrKeyboardFocus.None
    }
    // nunca llegó (un panel lo tenía): no se queda con el teclado tomado
    Timer { id: give; interval: 1500; onTriggered: root.mode = WlrKeyboardFocus.None }
    Timer { id: soften; interval: 120; onTriggered: { root.mode = WlrKeyboardFocus.OnDemand; check.restart() } }
    // si no llegó a recibirlo (un panel lo tenía), no queda a la espera
    Timer { id: check; interval: 400; onTriggered: if (!root.has) root.mode = WlrKeyboardFocus.None }
}
