import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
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
    working: picker.running || act.running      // elegir un color o leer un texto largo puede pasar de los 8 s

    // la pantalla en uso al pedir la captura: con varias, la foto salía con todas juntas y aplastadas en una
    property var scr: null
    screen: scr ?? Quickshell.screens[0]
    property string mode: "region"            // region | window | screen
    property rect sel: Qt.rect(0, 0, 0, 0)
    property var clients: []                   // ventanas de Hyprland (para el modo Ventana)
    // en la carpeta privada de la sesión: en /tmp, la foto que dejaba una cuenta impedía capturar a las demás
    readonly property string frozen: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/anura-captura.png"
    property bool ready: false
    readonly property bool hasSel: sel.width > 4 && sel.height > 4
    property real mx: -1; property real my: -1   // mouse (lupa)
    property var hoverClient: null               // ventana bajo el mouse en modo Ventana
    property bool dragging: false

    // primero se congela la pantalla y después se abre (así el overlay no sale en la foto)
    function start() {
        if (open || freeze.running) return
        ready = false; mode = "region"; sel = Qt.rect(0, 0, 0, 0); hoverClient = null; mx = -1
        const m = Hyprland.focusedMonitor
        scr = Quickshell.screens.find(s => m && s.name === m.name) ?? Quickshell.screens[0]
        clientsProc.ws = m?.activeWorkspace?.id ?? 0
        clientsProc.running = true
        freeze.running = true
    }
    Connections { target: Overlays; function onCaptureRequested() { win.start() } }
    // recién creado por el pedido de captura (ver shell.qml): arranca de una vez
    Component.onCompleted: start()
    onModeChanged: if (mode === "screen") sel = Qt.rect(0, 0, width, height)

    // la pantalla, congelada antes de mostrar el overlay
    Process {
        id: freeze
        command: ["grim", "-o", win.scr?.name ?? "", win.frozen]
        onExited: code => {
            if (code !== 0) { Notifs.toast("No se pudo capturar", "Vuelve a intentarlo", "dialog-warning-symbolic"); return }
            shot.source = ""; shot.source = "file://" + win.frozen; win.ready = true
            Overlays.open("capture")
        }
    }
    Process {
        id: clientsProc
        property int ws: 0
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: { try {
                // solo las que se ven: las de otros escritorios y las minimizadas también vienen en la lista
                win.clients = JSON.parse(text).filter(c => c.mapped && !c.hidden && c.workspace.id === clientsProc.ws)
                                  .map(c => Object.assign(c, { at: [c.at[0] - win.scr.x, c.at[1] - win.scr.y] }))
            } catch (e) { win.clients = [] } }
        }
    }

    // Recorta la imagen congelada con Qt (sin depender de ImageMagick) y luego
    // copia, guarda o la pasa por zbarimg / tesseract si están instalados.
    readonly property string cutPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/anura-recorte.png"
    // «Fijar»: el recorte queda flotando sobre las ventanas, en el mismo lugar (PinLayer.qml)
    function pin() {
        const s = sel, path = Stickies.nextPath(), scr = win.screen
        const ok = cropper.grabToImage(r => {
            Overlays.close()
            if (!r.saveToFile(path)) { Notifs.toast("No se pudo fijar la captura", "", "dialog-warning-symbolic"); return }
            Notifs.cue("camera-shutter")
            Stickies.screen = scr
            Stickies.add(path, s.x, s.y, s.width, s.height)
        }, Qt.size(Math.round(s.width), Math.round(s.height)))
        if (!ok) { Overlays.close(); Notifs.toast("No se pudo capturar", "Vuelve a intentarlo", "dialog-warning-symbolic") }
    }
    function run(action) {
        if (!hasSel) return
        // el overlay se cierra recién con el recorte listo: grabToImage necesita que la ventana dibuje un
        // cuadro más, y cerrarla antes dejaba la captura sin hacer (Copiar, Guardar, QR y Texto no hacían nada)
        const ok = cropper.grabToImage(r => {
            Overlays.close()
            if (!r.saveToFile(win.cutPath)) { Notifs.toast("No se pudo guardar la captura", "", "dialog-warning-symbolic"); return }
            Notifs.cue("camera-shutter")
            const out = win.cutPath
            const cmds = {
                copy: 'wl-copy < ' + out + ' && echo ok',
                save: 'd=$(xdg-user-dir PICTURES 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Imágenes"; d="$d/Capturas"; mkdir -p "$d" && f="$d/Captura $(date "+%Y-%m-%d a las %H.%M.%S").png"; b="${f%.png}"; n=2; while [ -e "$f" ]; do f="$b ($n).png"; n=$((n + 1)); done; cp ' + out + ' "$f" && wl-copy < "$f" && echo "$f"',
                edit: 'command -v satty >/dev/null || { echo "falta:satty"; exit; }; d=$(xdg-user-dir PICTURES 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Imágenes"; mkdir -p "$d/Capturas"; satty --filename ' + out + ' --output-filename "$d/Capturas/Captura $(date "+%Y-%m-%d a las %H.%M.%S").png" --copy-command wl-copy --early-exit >/dev/null 2>&1 & echo ok',
                qr:   'command -v zbarimg >/dev/null || { echo "falta:zbar"; exit; }; t=$(zbarimg -q --raw ' + out + ') && printf %s "$t" | wl-copy; echo "qr:$t"',
                ocr:  'command -v tesseract >/dev/null || { echo "falta:tesseract"; exit; }; t=$(tesseract ' + out + ' - -l spa+eng 2>/dev/null) && printf %s "$t" | wl-copy; echo "ocr:$t"'
            }
            act.action = action
            act.command = ["sh", "-c", cmds[action]]
            act.running = true
        }, Qt.size(Math.round(win.sel.width), Math.round(win.sel.height)))
        if (!ok) { Overlays.close(); Notifs.toast("No se pudo capturar", "Vuelve a intentarlo", "dialog-warning-symbolic") }
    }
    // guardar lo que ya se copió (desde el aviso)
    function saveCopied() {
        act.action = "save"
        act.command = ["sh", "-c", 'd=$(xdg-user-dir PICTURES 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Imágenes"; d="$d/Capturas"; mkdir -p "$d" && f="$d/Captura $(date "+%Y-%m-%d a las %H.%M.%S").png" && cp "$1" "$f" && echo "$f"', "guardar", cutPath]
        act.running = true
    }
    // pantalla completa dentro de unos segundos (para menús que se cierran al capturar)
    function delayed(sec) {
        Overlays.close()
        Notifs.toast("Captura en " + sec + " s", "Prepara la pantalla; se guarda en Imágenes › Capturas", "alarm-symbolic")
        Quickshell.execDetached(["sh", "-c", "sleep " + sec + "; exec anura-screenshot completa"])
    }
    // cuentagotas: copia el color de un punto (hyprpicker)
    function colorFormats(hex) {
        const n = parseInt(hex.slice(1), 16), r = n >> 16 & 255, g = n >> 8 & 255, b = n & 255
        const R = r / 255, G = g / 255, B = b / 255, mx = Math.max(R, G, B), mn = Math.min(R, G, B), l = (mx + mn) / 2
        let h = 0, s = 0
        if (mx !== mn) {
            const d = mx - mn
            s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
            h = mx === R ? (G - B) / d + (G < B ? 6 : 0) : mx === G ? (B - R) / d + 2 : (R - G) / d + 4
            h *= 60
        }
        return { rgb: "rgb(" + r + ", " + g + ", " + b + ")",
                 hsl: "hsl(" + Math.round(h) + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)" }
    }
    function pickColor() {
        Overlays.close()
        picker.running = true
    }
    Process {
        id: picker
        command: ["sh", "-c", "sleep 0.3; command -v hyprpicker >/dev/null || { echo falta; exit; }; hyprpicker -a -f hex 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const c = text.trim()
                if (c === "falta") Notifs.toast("Falta hyprpicker", "Instálalo para elegir colores", "dialog-warning-symbolic")
                else if (/^#[0-9a-fA-F]{6}$/.test(c)) {
                    // el HEX ya quedó en el portapapeles (y en su historial); RGB y HSL a un clic
                    const f = win.colorFormats(c)
                    const copy = t => () => Quickshell.execDetached(["wl-copy", "--", t])
                    Notifs.toast("Color copiado", c.toUpperCase(), "color-select-symbolic",
                                 { actions: [{ t: f.rgb, a: copy(f.rgb) }, { t: f.hsl, a: copy(f.hsl) }] })
                }
            }
        }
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
                // sin respuesta = el comando falló (disco lleno, carpeta sin permiso…)
                else if (t === "") Notifs.toast(act.action === "save" ? "No se pudo guardar la captura" : act.action === "edit" ? "No se pudo abrir el editor" : "No se pudo copiar la captura",
                    act.action === "save" ? "Revisa el espacio libre y los permisos de Imágenes" : "Vuelve a intentarlo", "dialog-warning-symbolic")
                else if (act.action === "copy") Notifs.toast("Captura copiada", "Pégala con Ctrl+V donde quieras", "edit-copy-symbolic",
                    { image: win.cutPath, actions: [{ t: "Guardar también", a: () => win.saveCopied() }] })
                else if (act.action === "save") Notifs.toast("Captura guardada", "Imágenes › Capturas · también quedó copiada", "camera-photo-symbolic",
                    { image: t, tap: () => Quickshell.execDetached(["xdg-open", t]),
                      actions: [{ t: "Abrir", a: () => Quickshell.execDetached(["xdg-open", t]) },
                                { t: "Mostrar en la carpeta", a: () => Quickshell.execDetached(["thunar", t.replace(/\/[^\/]*$/, "")]) },
                                { t: "Al celular", a: () => Quickshell.execDetached(["qs", "-p", Quickshell.shellDir + "/shell.qml", "ipc", "call", "share", "file", t]) }] })
                else if (act.action === "qr") Notifs.toast(t.length > 3 ? "QR copiado" : "No se encontró un QR", t.slice(3), "edit-copy-symbolic")
                else if (act.action === "ocr") Notifs.toast(t.length > 4 ? "Texto copiado" : "No se encontró texto", t.slice(4).split("\n")[0], "edit-copy-symbolic",
                    t.length > 4 ? { actions: [{ t: "Traducir", a: () => Ribbit.translate(t.slice(4)) }, { t: "Preguntar a Ribbit", a: () => Ribbit.explain(t.slice(4)) }] } : undefined)
            }
        }
    }

    // Teclado: Enter o Ctrl+C copia, Ctrl+S guarda, R/V/P cambia de modo,
    // flechas mueven la selección (Mayús: de a 10 px) y Ctrl+flechas la agrandan o achican
    onKeyPressed: event => {
        const k = event.key, ctrl = event.modifiers & Qt.ControlModifier, step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
        if ((k === Qt.Key_Return || k === Qt.Key_Enter || (k === Qt.Key_C && ctrl)) && hasSel) run("copy")
        else if (k === Qt.Key_S && ctrl) run("save")
        else if (k === Qt.Key_R && !ctrl) { sel = Qt.rect(0, 0, 0, 0); mode = "region" }
        else if (k === Qt.Key_V && !ctrl) { sel = Qt.rect(0, 0, 0, 0); mode = "window" }
        else if (k === Qt.Key_P && !ctrl) mode = "screen"
        else if (k === Qt.Key_E && !ctrl && hasSel) run("edit")
        else if (k === Qt.Key_F && !ctrl && hasSel) pin()
        else if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k) && hasSel && mode === "region") {
            const dx = k === Qt.Key_Left ? -step : k === Qt.Key_Right ? step : 0
            const dy = k === Qt.Key_Up ? -step : k === Qt.Key_Down ? step : 0
            if (ctrl) sel = Qt.rect(sel.x, sel.y, Math.max(8, sel.width + dx), Math.max(8, sel.height + dy))
            else sel = Qt.rect(Math.max(0, Math.min(width - sel.width, sel.x + dx)), Math.max(0, Math.min(height - sel.height, sel.y + dy)), sel.width, sel.height)
        } else return
        event.accepted = true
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
        // guías de tercios para encuadrar (solo si la selección es grande)
        Repeater {
            model: parent.width > 120 && parent.height > 120 ? [1, 2] : []
            Item {
                required property int modelData
                anchors.fill: parent
                Rectangle { x: parent.width * modelData / 3; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, 0.22) }
                Rectangle { y: parent.height * modelData / 3; height: 1; width: parent.width; color: Qt.rgba(1, 1, 1, 0.22) }
            }
        }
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
        // en modo Ventana: de qué ventana se trata
        Rectangle {
            visible: win.mode === "window" && win.hoverClient !== null
            anchors.centerIn: parent
            width: Math.min(parent.width - Theme.space4, wt.implicitWidth + Theme.space4 * 2); height: 36; radius: 18
            color: Qt.rgba(0, 0, 0, 0.6)
            Txt { id: wt; anchors.centerIn: parent; width: parent.width - Theme.space4 * 2; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                  text: win.hoverClient ? (win.hoverClient.title || win.hoverClient.class) : ""; color: "white"; font.weight: Font.Medium }
        }
        Rectangle {
            x: Theme.space2; y: Theme.space2
            width: dims.implicitWidth + Theme.space3 * 2; height: 26; radius: Theme.radiusXs
            color: Qt.rgba(0, 0, 0, 0.6)
            Txt { id: dims; anchors.centerIn: parent; width: implicitWidth; text: Math.round(win.sel.width) + " × " + Math.round(win.sel.height); font.family: Theme.fontMono; font.pixelSize: Theme.monoSize }
        }
    }

    // Elegir región / ventana. En Región, con una selección hecha: arrastrar dentro la mueve,
    // las esquinas la agrandan, doble clic copia y clic derecho la borra (sin selección, cierra).
    MouseArea {
        id: ma
        anchors.fill: parent
        enabled: win.ready
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        property point o
        property rect start
        property int drag: 0                     // 0 nueva, 1 mover, 2 esquina
        property int cx: 0; property int cy: 0   // esquina tomada
        function windowAt(x, y) {
            return win.clients.filter(c => x >= c.at[0] && x < c.at[0] + c.size[0] && y >= c.at[1] && y < c.at[1] + c.size[1])
                              .sort((a, b) => (a.size[0] * a.size[1]) - (b.size[0] * b.size[1]))[0]
        }
        // qué hay bajo el mouse: -1 nada, 0 dentro, 1 esquina ↖↘, 2 esquina ↗↙
        function part(x, y) {
            if (win.mode !== "region" || !win.hasSel) return -1
            const s = win.sel, g = 14
            const ex = Math.abs(x - s.x) < g ? 0 : Math.abs(x - s.x - s.width) < g ? 1 : -1
            const ey = Math.abs(y - s.y) < g ? 0 : Math.abs(y - s.y - s.height) < g ? 1 : -1
            if (ex >= 0 && ey >= 0) return ex === ey ? 1 : 2
            return x > s.x && x < s.x + s.width && y > s.y && y < s.y + s.height ? 0 : -1
        }
        property int hoverPart: -1
        cursorShape: win.mode === "screen" ? Qt.ArrowCursor
                   : drag === 1 || hoverPart === 0 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                   : hoverPart === 1 ? Qt.SizeFDiagCursor : hoverPart === 2 ? Qt.SizeBDiagCursor
                   : win.mode === "window" ? Qt.PointingHandCursor : Qt.CrossCursor
        onPositionChanged: m => {
            win.mx = m.x; win.my = m.y
            if (!pressed) hoverPart = part(m.x, m.y)
            if (win.mode === "window") {
                const c = windowAt(m.x, m.y)
                win.hoverClient = c || null
                win.sel = c ? Qt.rect(c.at[0], c.at[1], c.size[0], c.size[1]) : Qt.rect(0, 0, 0, 0)
            } else if (pressed && win.mode === "region") {
                if (drag === 1) {
                    win.sel = Qt.rect(Math.max(0, Math.min(win.width - start.width, start.x + m.x - o.x)),
                                      Math.max(0, Math.min(win.height - start.height, start.y + m.y - o.y)), start.width, start.height)
                } else if (drag === 2) {
                    const ax = cx ? start.x : start.x + start.width, ay = cy ? start.y : start.y + start.height
                    win.sel = Qt.rect(Math.min(ax, m.x), Math.min(ay, m.y), Math.abs(m.x - ax), Math.abs(m.y - ay))
                } else {
                    win.sel = Qt.rect(Math.min(o.x, m.x), Math.min(o.y, m.y), Math.abs(m.x - o.x), Math.abs(m.y - o.y))
                }
            }
        }
        onPressed: m => {
            if (m.button === Qt.RightButton) {
                if (win.hasSel && win.mode === "region") win.sel = Qt.rect(0, 0, 0, 0)
                else Overlays.close()
                return
            }
            if (win.mode !== "region") return
            win.dragging = true
            const p = part(m.x, m.y)
            o = Qt.point(m.x, m.y); start = win.sel
            if (p === 0) drag = 1
            else if (p > 0) {
                drag = 2
                cx = Math.abs(m.x - win.sel.x) < 14 ? 0 : 1
                cy = Math.abs(m.y - win.sel.y) < 14 ? 0 : 1
            } else { drag = 0; win.sel = Qt.rect(m.x, m.y, 0, 0) }
        }
        onReleased: { win.dragging = false; drag = 0; hoverPart = part(win.mx, win.my) }
        onClicked: m => { if (m.button === Qt.LeftButton && win.mode === "window" && win.hasSel) win.run("copy") }
        onDoubleClicked: m => { if (m.button === Qt.LeftButton && win.hasSel) win.run("copy") }
    }

    // Lupa: aumenta 4× alrededor del mouse para elegir el borde exacto, con las coordenadas
    Item {
        id: loupe
        readonly property int z4: 4
        visible: win.ready && win.mode === "region" && win.mx >= 0 && (win.dragging || !win.hasSel) && ma.hoverPart !== 0
        width: 128; height: 128 + 26
        x: win.mx + 24 + width > win.width ? win.mx - 24 - width : win.mx + 24
        y: win.my + 24 + height > win.height ? win.my - 24 - height : win.my + 24
        Rectangle {
            id: lens
            width: 128; height: 128; radius: 6   // clip es rectangular: esquina casi recta para que no asome la imagen
            color: "black"
            clip: true
            border.width: 2; border.color: Theme.accentPurple
            Image {
                x: 64 - win.mx * loupe.z4; y: 64 - win.my * loupe.z4
                width: win.width * loupe.z4; height: win.height * loupe.z4
                source: loupe.visible ? shot.source : ""
                smooth: false
                cache: true
            }
            Rectangle { x: 63; y: 48; width: 2; height: 32; color: Qt.alpha(Theme.accentPurple, 0.9) }
            Rectangle { x: 48; y: 63; width: 32; height: 2; color: Qt.alpha(Theme.accentPurple, 0.9) }
            Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: 2; border.color: Theme.accentPurple }
        }
        Rectangle {
            anchors.horizontalCenter: lens.horizontalCenter; y: 128 + 4
            width: co.implicitWidth + Theme.space3 * 2; height: 22; radius: 11
            color: Qt.rgba(0, 0, 0, 0.65)
            Txt { id: co; anchors.centerIn: parent; width: implicitWidth; text: Math.round(win.mx) + ", " + Math.round(win.my); color: "white"; font.family: Theme.fontMono; font.pixelSize: Theme.monoSize - 1 }
        }
    }

    // Ayuda arriba, mientras no hay selección
    Rectangle {
        visible: win.ready && !win.hasSel && win.mode === "region"
        anchors.horizontalCenter: parent.horizontalCenter
        y: Theme.barMargin + Theme.barHeight + Theme.space4
        width: help.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
        color: Qt.rgba(0, 0, 0, 0.6)
        // las teclas como teclas, igual que en el pie del lanzador
        Row {
            id: help
            anchors.centerIn: parent; spacing: Theme.space3
            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Arrastra para elegir"; color: "white" }
            Repeater {
                model: [{ k: "R", t: "región" }, { k: "V", t: "ventana" }, { k: "P", t: "pantalla" }, { k: "Esc", t: "salir" }]
                Row {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.space1
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.max(20, kc.implicitWidth + 12); height: 20; radius: 5
                        color: Qt.rgba(1, 1, 1, 0.12); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                        Txt { id: kc; anchors.centerIn: parent; width: implicitWidth; text: modelData.k; color: "white"; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold } }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: modelData.t; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: Theme.labelSize }
                }
            }
        }
    }

    // ── Barra de herramientas ──
    GlassPanel {
        id: bar
        visible: win.ready
        elevated: true
        blockInput: true
        radius: Theme.radiusMd + 2
        anchors.horizontalCenter: parent.horizontalCenter
        // bajo la selección; si no cabe, encima; si tampoco, abajo de la pantalla
        readonly property real below: win.sel.y + win.sel.height + Theme.space4
        readonly property real limit: parent.height - height - Theme.space6
        y: !(win.hasSel && win.mode !== "screen") ? limit
           : below <= limit ? below
           : win.sel.y - height - Theme.space4 >= Theme.space6 ? win.sel.y - height - Theme.space4 : limit
        Behavior on y { enabled: !win.dragging; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        width: tools.implicitWidth + Theme.space2 * 2
        height: 52
        Row {
            id: tools
            anchors.centerIn: parent
            spacing: Theme.space2
            Repeater {
                model: [["region", "Región", "image-crop-symbolic"], ["window", "Ventana", "window-symbolic"], ["screen", "Pantalla completa", "video-display-symbolic"]]
                Rectangle {
                    required property var modelData
                    readonly property bool on: win.mode === modelData[0]
                    anchors.verticalCenter: parent.verticalCenter
                    width: mrow.implicitWidth + Theme.space4 * 2; height: 36; radius: Theme.radiusXs + 2
                    color: on ? Theme.tonalContainer : Theme.hoverTint
                    border.width: on ? 0 : 1; border.color: Theme.borderSpecular
                    Row {
                        id: mrow; anchors.centerIn: parent; spacing: Theme.space2
                        Icon { anchors.verticalCenter: parent.verticalCenter; size: 16; themeName: modelData[2]; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: modelData[1]; font.weight: Font.Medium; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.sel = Qt.rect(0, 0, 0, 0); win.mode = modelData[0] } }
                }
            }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
            // temporizador y cuentagotas
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "alarm-symbolic"; text: "3 s"; onClicked: win.delayed(3) }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "color-select-symbolic"; text: "Color"; onClicked: win.pickColor() }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "view-grid-symbolic"; text: "QR"; onClicked: win.run("qr") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "format-justify-left-symbolic"; text: "Texto"; onClicked: win.run("ocr") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "document-edit-symbolic"; text: "Editar"; onClicked: win.run("edit") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "view-pin-symbolic"; text: "Fijar"; onClicked: if (win.hasSel) win.pin() }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: Theme.separator }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; accent: true; themeIcon: "edit-copy-symbolic"; text: "Copiar"; onClicked: win.run("copy") }
            GlassButton { anchors.verticalCenter: parent.verticalCenter; height: 36; radius: Theme.radiusXs + 2; themeIcon: "document-save-symbolic"; text: "Guardar"; onClicked: win.run("save") }
            IslandButton { anchors.verticalCenter: parent.verticalCenter; onClicked: Overlays.close(); Icon { name: "close"; size: 14 } }
        }
    }
}
