import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Bluetooth
import "../../theme"
import "../../components"
import "../../services"

// Cápsula breve bajo la isla central para cambios de estado que no tienen otro aviso:
// Bloq Mayús, micrófono silenciado, distribución del teclado, cargador (Avisos) y dispositivos
// Bluetooth al conectarse, con su batería. Nada corre mientras no
// cambia algo: Bloq Mayús llega por IPC (atajo de Hyprland sin consumir la tecla), el
// micrófono por PipeWire y la distribución por el evento «activelayout» de Hyprland. La ventana
// existe solo mientras se ve.
Scope {
    id: win
    property string label: ""
    property string glyph: ""        // letra dentro de la tecla (Bloq Mayús)
    property string icon: ""         // o un ícono
    property bool on: false          // resalta la tecla en el acento
    property bool _ready: false      // ignora los valores del arranque
    Timer { running: true; interval: 3000; onTriggered: win._ready = true }

    function show(label, glyph, icon, on) {
        win.label = label; win.glyph = glyph; win.icon = icon; win.on = on
        hide.restart()
    }
    function check() { if (!probe.running) probe.running = true }

    Process {
        id: probe
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards || []
                    const main = kb.find(k => k.main) || kb[0]
                    if (!main) return
                    win.show(main.capsLock ? "Mayúsculas activadas" : "Mayúsculas desactivadas", "A", "", !!main.capsLock)
                } catch (e) { /* sin el dato no se muestra la pastilla */ }
            }
        }
    }
    Connections {
        target: SystemStatus
        function onMicMutedChanged() {
            if (win._ready && SystemStatus.hasMic)
                win.show(SystemStatus.micMuted ? "Micrófono silenciado" : "Micrófono activado", "",
                         SystemStatus.micMuted ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic",
                         !SystemStatus.micMuted)
        }
    }
    Connections {
        target: Avisos
        function onChip(label, icon, on) { if (win._ready) win.show(label, "", icon, on) }
    }
    // un dispositivo Bluetooth se conecta o desconecta: su nombre y, si la informa, su batería
    // (audífonos, mandos). La batería puede llegar un instante después de conectar: se espera un poco.
    Instantiator {
        model: Bluetooth.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectedChanged() {
                if (!win._ready) return
                if (!modelData.connected) { win.show(modelData.name + " desconectado", "", "bluetooth-disabled-symbolic", false); return }
                btLater.dev = modelData
                btLater.restart()
            }
        }
    }
    Timer {
        id: btLater
        property var dev: null
        interval: 1500
        onTriggered: {
            if (!dev || !dev.connected) return
            const pct = dev.batteryAvailable ? " · " + Math.round(dev.battery * 100) + " %" : ""
            const ic = /audio|head|ear|speaker/i.test(dev.icon || "") ? "audio-headphones-symbolic"
                     : /input-gaming|joystick/i.test(dev.icon || "") ? "input-gaming-symbolic" : "bluetooth-active-symbolic"
            win.show(dev.name + pct, "", ic, true)
        }
    }
    property string _layout: ""
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "activelayout") return
            const name = ev.data.slice(ev.data.indexOf(",") + 1)
            if (win._ready && win._layout !== "" && name !== win._layout) win.show("Teclado: " + name, "", "input-keyboard-symbolic", true)
            win._layout = name
        }
    }
    Timer { id: hide; interval: 1400 }

    LazyWindow {
        wanted: hide.running
        PanelWindow {
            id: view
            property bool shown: false      // falso al crearse: entra con resorte
            Component.onCompleted: Qt.callLater(() => view.shown = Qt.binding(() => hide.running))
            WlrLayershell.namespace: "anura-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true }
            margins.top: Theme.barMargin + Theme.barHeight + Theme.space3
            // ancho final (no el animado de la cápsula): si no, la ventana recorta el contenido mientras crece
            implicitWidth: row.implicitWidth + Theme.space4 * 2 + Theme.space6
            implicitHeight: chip.height + Theme.space4
            color: "transparent"
            mask: Region {}
            visible: chip.opacity > 0.01

            Rectangle {
                id: chip
                anchors.horizontalCenter: parent.horizontalCenter
                y: Theme.space1
                width: row.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
                color: Prefs.solid ? Theme.menuSmoke : Theme.menuGlass
                border.width: 1; border.color: Theme.borderSpecular
                // entra con resorte; sale con un fundido rápido
                opacity: view.shown ? 1 : 0
                property real s: view.shown ? 1 : 0.98
                scale: s
                transform: Translate { y: view.shown ? 0 : -6; Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } } }
                Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Behavior on s { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Behavior on width { enabled: chip.opacity > 0.5; NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    // tecla dibujada: letra o ícono, encendida en el acento
                    Rectangle {
                        id: cap
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 6
                        // si cambia con la cápsula ya a la vista, la tecla se hunde como si la apretaran
                        Connections { target: win; function onLabelChanged() { if (view.shown) press.restart() } }
                        Hop { id: press; target: cap; low: 0.76 }
                        color: win.on ? Qt.alpha(Theme.accentPurple, 0.22) : Theme.pressTint
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Txt { visible: win.glyph !== ""; anchors.centerIn: parent; width: implicitWidth; text: win.glyph
                              font.pixelSize: Theme.labelSize; font.weight: Font.Bold
                              color: win.on ? Theme.accentPurple : Theme.textSecondary }
                        Icon { visible: win.icon !== ""; anchors.centerIn: parent; themeName: win.icon; size: 14
                               color: win.on ? Qt.lighter(Theme.accentPurple, 1.45) : Theme.textSecondary; tinted: true }
                    }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                        text: win.label
                        font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                    }
                }
            }
        }
    }
}
