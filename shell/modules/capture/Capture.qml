import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Captura inteligente (Figma Frame 26): se congela la pantalla, se elige
// Región (arrastrar), Ventana (clic sobre una) o Pantalla completa, y la
// barra de abajo copia, guarda, escanea un QR o copia el texto (OCR).
// Impr Pant la abre; Esc cancela.
OverlayWindow {
    id: win
    name: "capture"
    fullScreen: true

    property string mode: "region"            // region | window | screen
    property rect sel: Qt.rect(0, 0, 0, 0)
    property var clients: []                   // ventanas de Hyprland (para el modo Ventana)
    readonly property string frozen: "/tmp/ranitax-captura.png"
    property bool ready: false
    readonly property bool hasSel: sel.width > 4 && sel.height > 4

    // primero se congela la pantalla y después se abre (así el overlay no sale en la foto)
    function start() {
        if (open || freeze.running) return
        ready = false; mode = "region"; sel = Qt.rect(0, 0, 0, 0)
        clientsProc.running = true
        freeze.running = true
    }
    Connections { target: Overlays; function onCaptureRequested() { win.start() } }
    onModeChanged: if (mode === "screen") sel = Qt.rect(0, 0, width, height)

    // la pantalla, congelada antes de mostrar el overlay
    Process {
        id: freeze
        command: ["grim", win.frozen]
        onExited: code => {
            if (code !== 0) { Notifs.toast("No se pudo capturar", "Falta grim", "dialog-warning-symbolic"); return }
            shot.source = ""; shot.source = "file://" + win.frozen; win.ready = true
            Overlays.open("capture")
        }
    }
    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { try { win.clients = JSON.parse(text).filter(c => c.mapped && !c.hidden) } catch (e) { win.clients = [] } }
        }
    }

    // Recorta la imagen congelada con Qt (sin depender de ImageMagick) y luego
    // copia, guarda o la pasa por zbarimg / tesseract si están instalados.
    readonly property string cutPath: "/tmp/ranitax-recorte.png"
    function run(action) {
        if (!hasSel) return
        cropper.grabToImage(r => {
            if (!r.saveToFile(win.cutPath)) { Notifs.toast("No se pudo guardar la captura", "", "dialog-warning-symbolic"); return }
            const out = win.cutPath
            const cmds = {
                copy: 'wl-copy < ' + out + ' && echo ok',
                save: 'd="${XDG_PICTURES_DIR:-$HOME/Imágenes}/Capturas"; mkdir -p "$d" && f="$d/captura-$(date +%Y%m%d-%H%M%S).png" && cp ' + out + ' "$f" && wl-copy < "$f" && echo "$f"',
                qr:   'command -v zbarimg >/dev/null || { echo "falta:zbar"; exit; }; t=$(zbarimg -q --raw ' + out + ') && printf %s "$t" | wl-copy; echo "qr:$t"',
                ocr:  'command -v tesseract >/dev/null || { echo "falta:tesseract"; exit; }; t=$(tesseract ' + out + ' - -l spa+eng 2>/dev/null) && printf %s "$t" | wl-copy; echo "ocr:$t"'
            }
            act.action = action
            act.command = ["sh", "-c", cmds[action]]
            act.running = true
        }, Qt.size(Math.round(win.sel.width), Math.round(win.sel.height)))
        Overlays.close()
    }
    // lo que se recorta: la imagen congelada desplazada a la selección
    Item {
        id: cropper
        z: -1
        x: 0; y: 0
        width: Math.max(1, win.sel.width); height: Math.max(1, win.sel.height)
        clip: true
        Image {
            x: -win.sel.x; y: -win.sel.y
            width: win.width; height: win.height
            source: shot.source
            cache: false
        }
    }
    Process {
        id: act
        property string action: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (t.startsWith("falta:")) Notifs.toast("Falta " + t.slice(6), "Instálalo para usar esta función", "dialog-warning-symbolic")
                else if (act.action === "copy") Notifs.toast("Captura copiada", "Pégala donde quieras", "edit-copy-symbolic")
                else if (act.action === "save") Notifs.toast("Captura guardada", t.replace(/^.*\/(Imágenes|Pictures)\//, "~/$1/"), "camera-photo-symbolic")
                else if (act.action === "qr") Notifs.toast(t.length > 3 ? "QR copiado" : "No se encontró un QR", t.slice(3), "edit-copy-symbolic")
                else if (act.action === "ocr") Notifs.toast(t.length > 4 ? "Texto copiado" : "No se encontró texto", t.slice(4).split("\n")[0], "edit-copy-symbolic")
            }
        }
    }

    onKeyPressed: event => {
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && hasSel) { run("copy"); event.accepted = true }
        else if (event.key === Qt.Key_S && (event.modifiers & Qt.ControlModifier)) { run("save"); event.accepted = true }
    }

    Image {
        id: shot
        anchors.fill: parent
        visible: win.ready
        fillMode: Image.Stretch
        cache: false
    }

    // velo con hueco en la selección (cuatro rectángulos)
    Item {
        anchors.fill: parent
        visible: win.ready
        readonly property color dim: Qt.rgba(0, 0, 0, 0.5)
        Rectangle { color: parent.dim; x: 0; y: 0; width: parent.width; height: win.hasSel ? win.sel.y : parent.height }
        Rectangle { visible: win.hasSel; color: parent.dim; x: 0; y: win.sel.y + win.sel.height; width: parent.width; height: parent.height - y }
        Rectangle { visible: win.hasSel; color: parent.dim; x: 0; y: win.sel.y; width: win.sel.x; height: win.sel.height }
        Rectangle { visible: win.hasSel; color: parent.dim; x: win.sel.x + win.sel.width; y: win.sel.y; width: parent.width - x; height: win.sel.height }
    }

    // marco de la selección con esquinas
    Item {
        visible: win.ready && win.hasSel
        x: win.sel.x; y: win.sel.y; width: win.sel.width; height: win.sel.height
        Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.alpha(Theme.accentPurple, 0.9) }
        Repeater {
            model: [[0, 0], [1, 0], [0, 1], [1, 1]]
            Item {
                required property var modelData
                x: modelData[0] ? parent.width - 18 : 0
                y: modelData[1] ? parent.height - 18 : 0
                width: 18; height: 18
                Rectangle { x: modelData[0] ? 15 : 0; width: 3; height: 18; color: Theme.accentPurple }
                Rectangle { y: modelData[1] ? 15 : 0; width: 18; height: 3; color: Theme.accentPurple }
            }
        }
        Rectangle {
            x: Theme.space2; y: Theme.space2
            width: dims.implicitWidth + Theme.space3 * 2; height: 26; radius: Theme.radiusXs
            color: Qt.rgba(0, 0, 0, 0.6)
            Txt { id: dims; anchors.centerIn: parent; width: implicitWidth; text: Math.round(win.sel.width) + " × " + Math.round(win.sel.height); font.family: Theme.fontMono; font.pixelSize: Theme.monoSize }
        }
    }

    // elegir región / ventana
    MouseArea {
        anchors.fill: parent
        enabled: win.ready && win.mode !== "screen"
        cursorShape: Qt.CrossCursor
        hoverEnabled: win.mode === "window"
        property point o
        function windowAt(x, y) {
            return win.clients.filter(c => x >= c.at[0] && x < c.at[0] + c.size[0] && y >= c.at[1] && y < c.at[1] + c.size[1])
                              .sort((a, b) => (a.size[0] * a.size[1]) - (b.size[0] * b.size[1]))[0]
        }
        onPositionChanged: m => {
            if (win.mode === "window") {
                const c = windowAt(m.x, m.y)
                win.sel = c ? Qt.rect(c.at[0], c.at[1], c.size[0], c.size[1]) : Qt.rect(0, 0, 0, 0)
            } else if (pressed) {
                win.sel = Qt.rect(Math.min(o.x, m.x), Math.min(o.y, m.y), Math.abs(m.x - o.x), Math.abs(m.y - o.y))
            }
        }
        onPressed: m => { if (win.mode === "region") { o = Qt.point(m.x, m.y); win.sel = Qt.rect(m.x, m.y, 0, 0) } }
    }

    // ── Barra de herramientas ──
    GlassPanel {
        id: bar
        visible: win.ready
        elevated: true
        blockInput: true
        radius: Theme.radiusMd + 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(parent.height - height - Theme.barMargin - Theme.dockHeight - Theme.space4,
                    win.hasSel && win.mode !== "screen" ? win.sel.y + win.sel.height + Theme.space4 : parent.height)
        width: tools.implicitWidth + Theme.space2 * 2
        height: 52
        Row {
            id: tools
            anchors.centerIn: parent
            spacing: Theme.space2
            Repeater {
                model: [["region", "Región"], ["window", "Ventana"], ["screen", "Pantalla completa"]]
                Rectangle {
                    required property var modelData
                    readonly property bool on: win.mode === modelData[0]
                    anchors.verticalCenter: parent.verticalCenter
                    width: ml.implicitWidth + Theme.space4 * 2; height: 36; radius: Theme.radiusXs + 2
                    color: on ? Theme.accentPurple : Theme.hoverTint
                    border.width: on ? 0 : 1; border.color: Theme.borderSpecular
                    Txt { id: ml; anchors.centerIn: parent; width: implicitWidth; text: modelData[1]; font.weight: Font.Medium; color: parent.on ? "white" : Theme.textPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.sel = Qt.rect(0, 0, 0, 0); win.mode = modelData[0] } }
                }
            }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.borderSpecular }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "view-grid-symbolic"; text: "Escanear QR"; onClicked: win.run("qr") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "format-justify-left-symbolic"; text: "Copiar texto / OCR"; onClicked: win.run("ocr") }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.borderSpecular }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; accent: true; themeIcon: "edit-copy-symbolic"; text: "Copiar"; onClicked: win.run("copy") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "document-save-symbolic"; text: "Guardar"; onClicked: win.run("save") }
            IslandButton { anchors.verticalCenter: parent.verticalCenter; onClicked: Overlays.close(); Icon { name: "close"; size: 14 } }
        }
    }
}
