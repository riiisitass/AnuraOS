import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

// Ventana base de todos los overlays (lanzador, popovers, Ribbit).
// - Abierta cuando Overlays.active === name (solo uno a la vez).
// - Ocupa la pantalla entre la barra y el dock: un clic fuera de la tarjeta la cierra,
//   y la barra y el dock siguen recibiendo clics (mask), así se puede saltar a otro overlay.
// - Esc cierra. Teclado exclusivo mientras está abierta.
// - Las tarjetas hijas usan `shown` para su animación (opacidad + resorte).
PanelWindow {
    id: win

    required property string name
    // falso un instante al crearse: así la tarjeta entra animada también cuando el overlay se crea al abrirlo
    property bool open: false
    Component.onCompleted: Qt.callLater(() => win.open = Qt.binding(() => Overlays.active === win.name))
    readonly property bool shown: open
    signal keyPressed(var event)      // teclas que el overlay no maneja
    signal keyReleased(var event)
    property bool keyboard: true
    property bool working: false      // algo suyo sigue en marcha ya cerrada (conectar al Wi-Fi, cuentagotas): no se libera aún
    property bool fullScreen: false   // también tapa barra y dock (captura, sesión)
    // Figma (Frames 8 y 11): el escritorio entero queda desenfocado y en penumbra.
    // Un velo apenas opaco basta: la regla de capa de anura-overlay lo desenfoca.
    property bool scrim: false
    // falso en los asistentes (bienvenida): un clic en el fondo o Esc no los cierran por accidente;
    // el clic afuera hace que la tarjeta «rebote» (señal nudge) para indicar que sigue ahí
    property bool dismissable: true
    signal nudge()

    // Franjas que quedan fuera (barra arriba, dock abajo)
    readonly property int topZone: fullScreen ? 0 : Theme.barMargin + Theme.barHeight
    readonly property int bottomZone: fullScreen ? 0 : Theme.barMargin + Theme.dockHeight

    default property alias content: layer.data

    // "anura-overlay" lleva el desenfoque de Hyprland (hypr/glass.lua); "anura-overlay-fijo" no: para las
    // pantallas que dibujan su propio fondo difuminado
    property string layerName: "anura-overlay"
    WlrLayershell.namespace: layerName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && keyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: open || layer.opacity > 0.01

    mask: Region { x: 0; y: win.topZone; width: win.width; height: Math.max(0, win.height - win.topZone - win.bottomZone) }

    Rectangle {
        visible: win.scrim
        anchors.fill: parent
        color: Theme.scrim
        opacity: layer.opacity
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.dismissable ? Overlays.close() : win.nudge()
    }

    Item {
        id: layer
        anchors.fill: parent
        opacity: win.open ? 1 : 0
        focus: true
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Keys.onEscapePressed: event => { if (win.dismissable) Overlays.close(); else win.keyPressed(event) }
        Keys.onPressed: event => win.keyPressed(event)
        Keys.onReleased: event => win.keyReleased(event)
    }

    onOpenChanged: if (open) layer.forceActiveFocus()
    // si desaparece lo que tenía el foco (el campo de la clave al conectarse, un botón que se oculta), nadie recibía
    // las teclas y Esc dejaba de cerrar: el foco vuelve al panel
    readonly property Item focused: layer.Window.activeFocusItem
    onFocusedChanged: Qt.callLater(win.keepFocus)
    function keepFocus() { if (win.open && (!win.focused || win.focused === layer.Window.contentItem)) layer.forceActiveFocus() }
}
