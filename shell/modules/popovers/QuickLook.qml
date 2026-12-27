import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"
import "../../services/Format.js" as Format

// Vista rápida (Espacio sobre un archivo del escritorio, o «Vista rápida» en Archivos):
// fotos, PDF (← y → pasan las páginas), texto, audio y video sin abrir una app. Espacio o Esc la
// cierran; Enter abre el archivo con su app; ← y → pasan al archivo anterior o siguiente de la carpeta. Nada queda corriendo al cerrarla.
OverlayWindow {
    id: win
    name: "quicklook"
    scrim: true

    required property string path
    readonly property string fileName: path.replace(/\/+$/, "").replace(/^.*\//, "")
    property string mime: ""
    property string kind: ""        // image | pdf | text | audio | video | folder | zip | other
    property bool locked: false     // comprimido con contraseña
    // el índice dice qué archivos van cifrados, sin abrir ninguno (zip aquí; 7z con su propio programa)
    Process {
        id: lockProbe
        command: /\.7z$/i.test(win.path) ? ["sh", "-c", '7z l -slt -p "$1" 2>/dev/null | grep -q "^Encrypted = +" && echo True', "vista", win.path] : ["python3", "-c", "import sys,zipfile\ntry: print(any(i.flag_bits & 1 for i in zipfile.ZipFile(sys.argv[1]).infolist()))\nexcept Exception: pass", win.path]
        stdout: StdioCollector { onStreamFinished: win.locked = text.trim() === "True" }
    }
    property string info: ""        // tamaño · fecha (o elementos, en carpetas)
    property string dims: ""        // «1920 × 1080» en las fotos
    property string textBody: ""
    property string pdfPng: ""
    property int pdfPage: 1
    property int pdfPages: 1
    property var inside: []         // lo primero que hay en una carpeta o un comprimido: [esCarpeta, nombre]
    // Word, LibreOffice y presentaciones: dónde guardan el texto y con qué termina cada párrafo
    readonly property var office: /wordprocessingml/.test(mime) ? ["word/document.xml", /<\/w:p>/g] : /presentationml/.test(mime) ? ["ppt/slides/slide*.xml", /<\/a:p>/g]
        : /opendocument\.(text|presentation)$/.test(mime) ? ["content.xml", /<\/text:(p|h)>/g] : null
    property int total: 0
    // el video toma su forma: los del celular, en vertical, ya no quedan en una franja al medio
    readonly property real videoAr: video.sourceRect.height > 0 ? video.sourceRect.width / video.sourceRect.height : 16 / 9
    // qué es, en palabras; el ícono es el mismo del escritorio
    readonly property string kindName: {
        const e = fileName.indexOf(".") > 0 ? fileName.replace(/^.*\./, "").toLowerCase() : ""
        return kind === "" ? "" : kind === "folder" ? "Carpeta" : kind === "image" ? "Imagen" : kind === "pdf" ? "PDF" : kind === "audio" ? "Audio" : kind === "video" ? "Video" : kind === "zip" ? "Comprimido"
             : /^(docx?|odt)$/.test(e) ? "Documento" : /^(pptx?|odp)$/.test(e) ? "Presentación" : /^(xlsx?|ods|csv)$/.test(e) ? "Hoja de cálculo"
             : kind === "text" ? (lang !== "" ? "Código" : "Texto") : "Archivo"
    }
    readonly property string kindIcon: kind === "folder" ? "folder" : iconOf(fileName)
    // los demás archivos de la misma carpeta, en el orden de Archivos
    property var around: []
    readonly property int at: around.indexOf(fileName)
    readonly property bool media: kind === "audio" || kind === "video"
    // guiones y configuración: con colores; el texto corriente, tal cual
    readonly property string lang: ({ sh: "sh", bash: "sh", zsh: "sh", py: "py", js: "js", ts: "js", json: "js", qml: "js", css: "js", c: "js", h: "js", cpp: "js", rs: "js", go: "js", java: "js",
        lua: "lua", sql: "sql", toml: "sh", yaml: "sh", yml: "sh", conf: "sh", ini: "sh" })[fileName.replace(/^.*\./, "").toLowerCase()] ?? (/shellscript/.test(mime) ? "sh" : /python/.test(mime) ? "py" : "")
    readonly property string pdfOut: Quickshell.env("XDG_RUNTIME_DIR") + "/anura-vista"

    onOpenChanged: { if (open) { around = []; trail = []; load(); siblings.running = true } else player.stop() }
    onPathChanged: if (open) Qt.callLater(load)      // después de que las órdenes tomen la ruta nueva
    function load() {
        if (!path) return
        player.stop(); player.source = ""
        kind = ""; mime = ""; info = ""; dims = ""; textBody = ""; pdfPng = ""; pdfPage = 1; pdfPages = 1; inside = []; total = 0
        if (probe.running) probe.again = true
        else probe.running = true
    }
    // dentro de una carpeta: cambia de sitio, así que los vecinos son otros
    property var trail: []          // carpetas por las que se entró: Retroceso vuelve
    function goTo(p) { around = []; Overlays.lookPath = p; Qt.callLater(() => siblings.running = true) }
    function back() { const p = trail[trail.length - 1]; trail = trail.slice(0, -1); if (p) goTo(p) }
    function enter(name) { trail = trail.concat([path]); goTo(path.replace(/\/+$/, "") + "/" + name) }
    function step(d) {
        const n = at + d
        if (at >= 0 && n >= 0 && n < around.length) Overlays.lookPath = path.replace(/[^\/]*\/?$/, "") + around[n]
    }
    function clock(ms) { const s = Math.max(0, Math.floor(ms / 1000)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    function toggle() { if (player.playbackState === MediaPlayer.PlayingState) player.pause(); else player.play() }
    Process {
        id: siblings
        command: ["sh", "-c", 'find "$(dirname -- "$1")" -mindepth 1 -maxdepth 1 -type f ! -name ".*" -printf "%f\\n" | head -2000', "vista", win.path]
        stdout: StdioCollector {
            onStreamFinished: win.around = text.split("\n").filter(x => x).sort((a, b) => a.localeCompare(b, Qt.locale("es_ES").name))
        }
    }
    function openWith() { Overlays.close(); Quickshell.execDetached(["xdg-open", path]) }
    onKeyPressed: event => {
        if (event.key === Qt.Key_Space) { Overlays.close(); event.accepted = true }
        else if (event.key === Qt.Key_Backspace && trail.length) { back(); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { openWith(); event.accepted = true }
        else if (kind === "pdf" && [Qt.Key_Left, Qt.Key_Up, Qt.Key_PageUp].includes(event.key)) { turn(-1); event.accepted = true }
        else if (kind === "pdf" && [Qt.Key_Right, Qt.Key_Down, Qt.Key_PageDown].includes(event.key)) { turn(1); event.accepted = true }
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) { step(event.key === Qt.Key_Left ? -1 : 1); event.accepted = true }
    }
    // pasar de página: si se aprieta varias veces seguidas, se dibuja solo la última
    function turn(d) {
        const n = Math.max(1, Math.min(pdfPages, pdfPage + d))
        if (n === pdfPage) return
        pdfPage = n
        if (!pdf.running) pdf.draw()
    }

    // tipo, tamaño y fecha en una sola pasada
    Process {
        id: probe
        property bool again: false
        onExited: if (again) { again = false; Qt.callLater(() => probe.running = true) }
        command: ["sh", "-c", 'f="$1"; if [ -d "$f" ]; then echo "inode/directory"; echo "$(find "$f" -mindepth 1 -maxdepth 1 | wc -l)"; '
            + 'else file -b --mime-type -- "$f"; stat -c %s -- "$f"; fi; date -r "$f" "+%-d %b %Y, %H:%M"; '
            + '[ -d "$f" ] && find "$f" -mindepth 1 -maxdepth 1 ! -name ".*" -printf "%y%f\\n" | LC_ALL=C sort | head -8', "vista", win.path]
        stdout: StdioCollector {
            onStreamFinished: {
                if (probe.again) return
                const l = text.trim().split("\n")
                win.mime = l[0] || ""
                const m = win.mime
                const n = parseInt(l[1] || "0")
                win.kind = m === "inode/directory" ? "folder"
                         : m.startsWith("image/") ? "image"
                         : m === "application/pdf" ? "pdf"
                         : m.startsWith("audio/") ? "audio"
                         : m.startsWith("video/") ? "video"
                         : win.office ? "text"
                         : /^application\/(zip|x-tar|gzip|x-xz|x-bzip2|zstd|x-7z-compressed|x-rar|vnd\.rar)$/.test(m) ? "zip"
                         : m.startsWith("text/") || /json|[\/+]xml$|javascript|x-sh|x-shellscript|toml|yaml|x-empty/.test(m) ? "text"
                         : "other"
                win.info = (win.kind === "folder" ? (n === 1 ? "1 elemento" : n + " elementos") : win.human(n)) + (l[2] ? " · " + l[2] : "")
                if (win.kind === "folder") { win.total = n; win.inside = l.slice(3).map(x => [x[0] === "d", x.slice(1)]) }
                if (win.kind === "image") measure.running = true
                if (win.kind === "text") reader.running = true
                else if (win.kind === "zip") lister.running = true
                else if (win.kind === "pdf") pdf.draw()
                else if (win.kind === "audio" || win.kind === "video") { player.source = Paths.url(win.path); player.play() }
            }
        }
    }
    function iconOf(n) {
        const e = n.replace(/^.*\./, "").toLowerCase()
        return /^(png|jpe?g|webp|gif|svg|bmp|avif)$/.test(e) ? "image-x-generic" : /^(mp4|mkv|webm|mov|avi)$/.test(e) ? "video-x-generic" : /^(mp3|ogg|flac|wav|m4a|opus)$/.test(e) ? "audio-x-generic"
             : e === "pdf" ? "application-pdf" : /^(zip|rar|7z|gz|xz|zst|tar)$/.test(e) ? "package-x-generic" : /^(xlsx?|ods|csv)$/.test(e) ? "x-office-spreadsheet"
             : /^(pptx?|odp)$/.test(e) ? "x-office-presentation" : /^(docx?|odt)$/.test(e) ? "x-office-document" : "text-x-generic"
    }
    Process {
        id: measure
        property string of: ""
        onStarted: of = win.path
        command: ["file", "-b", "--", win.path]
        // «…, 1920x1080, …»: la última medida, porque antes puede venir la densidad («72x72»)
        stdout: StdioCollector { onStreamFinished: { const m = text.match(/\b\d{1,5} ?x ?\d{1,5}\b/g); if (m && measure.of === win.path) win.dims = m[m.length - 1].replace(/ ?x ?/, " × ") } }
    }
    function human(b) {
        if (b < 1000) return b === 1 ? "1 byte" : b + " bytes"       // como en Archivos: kB de 1000
        const u = ["kB", "MB", "GB", "TB"]
        let i = -1
        do { b /= 1000; i++ } while (b >= 1000 && i < u.length - 1)
        return (b < 10 ? b.toFixed(1) : Math.round(b)).toString().replace(".", ",") + " " + u[i]
    }
    // texto: los primeros 64 KB, sin tocar el resto
    Process {
        id: reader
        property string of: ""
        onStarted: of = win.path
        command: win.office ? ["sh", "-c", 'bsdtar -xOf "$1" "$2" 2>/dev/null | head -c 1500000', "vista", win.path, win.office[0]]
                            : ["head", "-c", "65536", "--", win.path]
        stdout: StdioCollector {
            onStreamFinished: {
                if (reader.of !== win.path) return
                if (!win.office) { win.textBody = text; return }
                const t = text.replace(win.office[1], "\n").replace(/<(w:tab|text:tab)\/>/g, "    ").replace(/<(w:br|text:line-break)\/>/g, "\n").replace(/<[^>]*>/g, "")
                    .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, "&").replace(/\n{3,}/g, "\n\n").trim()
                if (t === "") win.kind = "other"        // con contraseña, dañado o solo con imágenes: ficha simple
                else win.textBody = t.slice(0, 65536)
            }
        }
    }
    // comprimidos: qué traen, sin descomprimirlos
    Process {
        id: lister
        property string of: ""
        onStarted: of = win.path
        command: ["sh", "-c", 'bsdtar -tf "$1" 2>/dev/null | head -5000', "vista", win.path]
        onRunningChanged: if (running) { win.locked = false; lockProbe.running = true }
        stdout: StdioCollector {
            onStreamFinished: {
                if (lister.of !== win.path) return
                const top = {}
                for (const l of text.split("\n")) {
                    const p = l.replace(/^\.?\/+/, ""), i = p.indexOf("/")
                    if (p) top[i < 0 ? p : p.slice(0, i)] = top[i < 0 ? p : p.slice(0, i)] || i >= 0
                }
                const n = Object.keys(top).sort((a, b) => top[b] - top[a] || a.localeCompare(b))
                if (!n.length) { win.kind = "other"; return }
                win.total = n.length; win.inside = n.slice(0, 8).map(x => [top[x], x])
            }
        }
    }
    // PDF: la página a la vista como imagen, y cuántas tiene
    Process {
        id: pdf
        property int drawn: 0
        property string of: ""
        function draw() {
            drawn = win.pdfPage; of = win.path
            command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && pdftoppm -png -r 90 -f "$3" -l "$3" -singlefile -- "$1" "$2" && echo ok && pdfinfo -- "$1" 2>/dev/null | sed -n "s/^Pages: *//p"', "vista", win.path, win.pdfOut, String(drawn)]
            running = true
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                if (pdf.of !== win.path) return
                if (l[0] !== "ok") { win.kind = "other"; return }       // dañado o con contraseña: ficha simple
                if (+l[1] > 0) win.pdfPages = +l[1]
                win.pdfPng = "file://" + win.pdfOut + ".png?" + Date.now()
            }
        }
        onExited: if (win.kind === "pdf" && (win.pdfPage !== drawn || of !== win.path)) Qt.callLater(draw)
    }
    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}
        videoOutput: video
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg + 4
        // ancho según lo que se ve: las imágenes y los videos toman más lugar
        // fotos y PDF: la tarjeta toma la forma de la imagen (sin franjas vacías a los lados)
        readonly property real maxStageH: win.height - win.topZone - win.bottomZone - 48 - footer.height - Theme.space4 * 3
        readonly property real ar: win.kind === "image" && img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight
                                 : win.kind === "pdf" && page.implicitHeight > 0 ? page.implicitWidth / page.implicitHeight : win.kind === "video" ? win.videoAr : 0
        width: Math.min(win.width - 160,
                        ar > 0 ? Math.max(640, Math.min(960, maxStageH * ar + Theme.space4 * 2))
                        : win.kind === "image" || win.kind === "video" || win.kind === "pdf" ? 960 : win.kind === "text" ? 820 : 640)
        height: Math.min(win.height - win.topZone - win.bottomZone - 48, stage.height + footer.height + Theme.space4 * 3)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (win.topZone - win.bottomZone) / 2
        Behavior on width { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.5 } }
        Behavior on height { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.5 } }
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.94
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
        clip: true

        // ── lo que se ve ──
        Item {
            id: stage
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            readonly property real maxH: card.maxStageH
            readonly property bool brief: win.kind === "text" && body.prose && win.textBody.length > 0 && win.textBody.length < 200 && win.textBody.split("\n").length < 5
            height: win.kind === "image" ? Math.min(maxH, img.implicitHeight > 0 ? width * img.implicitHeight / img.implicitWidth : 360)
                  : win.kind === "pdf" ? Math.min(maxH, page.implicitHeight > 0 ? width * page.implicitHeight / page.implicitWidth : 480)
                  : win.kind === "video" ? Math.min(maxH, width / win.videoAr)
                  : win.kind === "text" ? Math.min(maxH, Math.max(brief ? 112 : 200, body.paintedHeight + Theme.space4 * 2))
                  // un par de líneas: letra más grande y caja a su medida, no un hueco
                  : win.kind === "audio" ? 272
                  : win.kind === "folder" && win.inside.length ? 104 + Math.ceil(win.inside.length / 2) * 36
                  : 220

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: Theme.sunken(0.28)
                visible: win.kind !== "image" && win.kind !== "pdf"
            }
            // la foto: esquinas redondeadas a su medida; la rueda acerca donde está el puntero, se arrastra y doble clic va y vuelve
            ClippingRectangle {
                id: frame
                readonly property real ar: img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight : 1
                anchors.centerIn: parent
                visible: win.kind === "image"
                width: Math.min(stage.width, stage.height * ar); height: width / ar
                radius: Theme.radiusMd; color: "transparent"
                property real zoom: 1
                property real ox: 0
                property real oy: 0
                function clampPan() { ox = Math.min(0, Math.max(width * (1 - zoom), ox)); oy = Math.min(0, Math.max(height * (1 - zoom), oy)) }
                function zoomTo(z, x, y) {
                    const n = Math.max(1, Math.min(8, z)), k = n / zoom
                    ox = x - (x - ox) * k; oy = y - (y - oy) * k; zoom = n; clampPan()
                }
                Connections { target: win; function onPathChanged() { frame.zoom = 1; frame.ox = 0; frame.oy = 0 } }
                Image {
                    id: img
                    x: frame.ox; y: frame.oy; width: frame.width * frame.zoom; height: frame.height * frame.zoom
                    source: win.kind === "image" ? Paths.url(win.path) : ""
                    sourceSize.width: 2400
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    onStatusChanged: if (status === Image.Error) win.kind = "other"      // formato que no se puede mostrar: ficha simple
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                }
                MouseArea {
                    anchors.fill: parent
                    property point last
                    cursorShape: frame.zoom > 1 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                    onPressed: m => last = Qt.point(m.x, m.y)
                    onPositionChanged: m => { frame.ox += m.x - last.x; frame.oy += m.y - last.y; last = Qt.point(m.x, m.y); frame.clampPan() }
                    onDoubleClicked: m => frame.zoomTo(frame.zoom > 1 ? 1 : 2.5, m.x, m.y)
                    onWheel: w => frame.zoomTo(frame.zoom * Math.pow(1.2, w.angleDelta.y / 120), w.x, w.y)
                }
                Rectangle {
                    visible: frame.zoom > 1.01
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space3 }
                    width: zt.implicitWidth + Theme.space4 * 2; height: 28; radius: 14; color: Qt.rgba(0, 0, 0, 0.66)
                    Txt { id: zt; anchors.centerIn: parent; width: implicitWidth; text: Math.round(frame.zoom * 100) + " %"; color: "white"; font.weight: Font.Medium }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                visible: win.kind === "pdf"
                width: page.paintedWidth; height: page.paintedHeight
                color: "white"; radius: 4
            }
            Image {
                id: page
                anchors.fill: parent
                visible: win.kind === "pdf"
                source: win.pdfPng
                asynchronous: true
                retainWhileLoading: true      // la página anterior queda hasta que la nueva está lista
                cache: false
                fillMode: Image.PreserveAspectFit
                opacity: status === Image.Ready || win.pdfPage > 1 || pdf.drawn > 1 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                // la rueda también pasa las páginas
                WheelHandler {
                    property real acc: 0
                    enabled: win.pdfPages > 1
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => {
                        acc += e.angleDelta.y
                        if (Math.abs(acc) >= 120) { win.turn(acc > 0 ? -1 : 1); acc = 0 }
                    }
                }
            }
            // «‹ 3 / 12 ›»
            Rectangle {
                visible: win.kind === "pdf" && win.pdfPages > 1
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space3 }
                width: pager.implicitWidth + 12; height: 34; radius: 17
                color: Qt.rgba(0, 0, 0, 0.66)
                Row {
                    id: pager
                    anchors.centerIn: parent; spacing: 4
                    component Turn: Rectangle {
                        property int dir: 1
                        readonly property bool can: dir < 0 ? win.pdfPage > 1 : win.pdfPage < win.pdfPages
                        width: 28; height: 28; radius: 14; color: th.hovered && can ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
                        Icon { anchors.centerIn: parent; themeName: parent.dir < 0 ? "go-previous-symbolic" : "go-next-symbolic"; size: 14; color: "white"; opacity: parent.can ? 1 : 0.35 }
                        HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: win.turn(parent.dir) }
                    }
                    Turn { dir: -1 }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: win.pdfPage + " / " + win.pdfPages; color: "white"; font.weight: Font.Medium }
                    Turn { dir: 1 }
                }
            }
            ClippingRectangle {
                anchors.fill: parent
                visible: win.kind === "video"
                radius: Theme.radiusMd; color: "transparent"
                VideoOutput { id: video; anchors.fill: parent }
            }
            Flickable {
                anchors.fill: parent
                id: page0
                anchors.margins: Theme.space4
                visible: win.kind === "text"
                contentHeight: body.paintedHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: body
                    width: parent.width
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    readonly property bool painted: win.lang !== "" && win.textBody.length <= 12000
                    textFormat: TextEdit.RichText      // siempre: al volver a texto simple quedaban los colores del archivo anterior
                    text: painted ? Format.code(win.textBody, win.lang, Theme.isDark
                            ? { comment: "#7C8AA5", string: "#F2C78A", number: "#C4A7FF", word: "#7DB7FF", call: "#8BE0D0" }
                            : { comment: "#5E6B82", string: "#8A4B00", number: "#6B3FC9", word: "#1D4FB8", call: "#0B6B5D" })
                        : "<div style=\"white-space: pre-wrap\">" + Format.esc(win.textBody) + "</div>"
                    color: Theme.textPrimary
                    selectionColor: Qt.alpha(Theme.accentPurple, 0.45)
                    // notas y textos con la letra de siempre; código y tablas de texto, con la de ancho fijo
                    readonly property bool prose: win.office !== null || win.lang === "" && !/\t| {3,}|[{};]\s*$/m.test(win.textBody.slice(0, 4000))
                    font.family: prose ? Theme.fontUi : Theme.fontMono
                    font.pixelSize: stage.brief ? Theme.bodySize + 6 : prose ? Theme.bodySize + 1 : Theme.bodySize - 1
                }
            }
            ScrollThumb { flick: page0 }
            // carpeta: qué hay dentro
            Column {
                visible: (win.kind === "folder" || win.kind === "zip") && win.inside.length > 0
                x: Theme.space6; y: Theme.space4
                width: parent.width - Theme.space6 * 2
                spacing: Theme.space3
                Row {
                    spacing: Theme.space3
                    Icon { size: 48; themeName: win.kind === "zip" ? "package-x-generic" : "folder" }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; font.weight: Font.DemiBold
                          text: win.total > win.inside.length ? "Los primeros " + win.inside.length + " de " + win.total : (win.total === 1 ? "1 elemento" : win.total + " elementos") + (win.locked ? " · con contraseña" : "") }
                }
                Grid {
                    columns: 2; columnSpacing: Theme.space4
                    readonly property real cell: (parent.width - columnSpacing) / 2
                    Repeater {
                        model: win.inside
                        Item {
                            required property var modelData
                            width: parent.cell; height: 36
                            // en una carpeta, tocar algo lo muestra; en un comprimido no, porque habría que descomprimirlo
                            readonly property bool can: win.kind === "folder"
                            Rectangle { anchors { fill: parent; leftMargin: -Theme.space2 } radius: Theme.radiusSm; color: inH.hovered && parent.can ? Theme.hoverTint : "transparent" }
                            HoverHandler { id: inH; cursorShape: parent.can ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            TapHandler { enabled: parent.can; onTapped: win.enter(parent.modelData[1]) }
                            Icon { id: ii; anchors.verticalCenter: parent.verticalCenter; size: 22; themeName: parent.modelData[0] ? "folder" : win.iconOf(parent.modelData[1]) }
                            Txt { anchors { left: ii.right; leftMargin: Theme.space2; right: parent.right; verticalCenter: parent.verticalCenter } text: parent.modelData[1]; elide: Text.ElideMiddle }
                        }
                    }
                }
            }
            // audio y lo demás: ícono grande; el audio, con su título
            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: win.kind === "audio" ? -32 : 0   // deja lugar a los controles
                width: parent.width - Theme.space6 * 2
                visible: (win.kind === "folder" || win.kind === "zip") && win.inside.length === 0 || win.kind === "audio" || win.kind === "other" || win.kind === ""
                spacing: Theme.space3
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 88
                    themeName: win.kind === "folder" ? "folder" : win.kind === "audio" ? "audio-x-generic"
                             : (win.mime ? win.mime.replace("/", "-") : "text-x-generic")
                    // el audio late suave al sonar
                    scale: win.kind === "audio" && player.playbackState === MediaPlayer.PlayingState ? 1.04 : 1
                    Behavior on scale { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.002 } }
                }
                Column {
                    visible: win.kind === "audio"
                    width: parent.width; spacing: 2
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2
                          text: player.metaData.stringValue(MediaMetaData.Title) || win.fileName.replace(/\.[^.]*$/, "") }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; visible: text !== ""
                          text: player.metaData.stringValue(MediaMetaData.ContributingArtist) || player.metaData.stringValue(MediaMetaData.AlbumArtist) }
                }
                Txt { visible: win.kind === "folder"; width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; text: "Carpeta vacía" }
            }
            // controles de audio y video: pausa, tiempo y avance (se toca o se arrastra)
            Rectangle {
                id: bar
                visible: win.media
                readonly property bool onVideo: win.kind === "video"
                readonly property color ink: onVideo ? "white" : Theme.textPrimary
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                height: 48; radius: 24
                color: onVideo ? Qt.rgba(0, 0, 0, 0.62) : Theme.hoverTint
                Rectangle {
                    id: pp
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 18
                    color: Theme.accentSolid
                    scale: ppArea.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: Motion.fast } }
                    Icon { anchors.centerIn: parent; size: 16; color: "white"; tinted: true
                           themeName: player.playbackState === MediaPlayer.PlayingState ? "media-playback-pause-symbolic" : "media-playback-start-symbolic" }
                    MouseArea { id: ppArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.toggle() }
                    KeyArea { name: player.playbackState === MediaPlayer.PlayingState ? "Pausar" : "Reproducir"; onActivated: win.toggle() }
                }
                Txt { id: now; anchors { left: pp.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter } width: 40; text: win.clock(player.position); color: bar.ink; font.pixelSize: Theme.labelSize + 1 }
                Txt { id: end; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } width: 40; horizontalAlignment: Text.AlignRight; text: win.clock(player.duration); color: bar.ink; opacity: 0.75; font.pixelSize: Theme.labelSize + 1 }
                Item {
                    id: track
                    anchors { left: now.right; leftMargin: Theme.space2; right: end.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    height: 28
                    readonly property real v: player.duration > 0 ? player.position / player.duration : 0
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.alpha(bar.ink, 0.24) }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * track.v; height: 4; radius: 2; color: bar.onVideo ? "white" : Theme.accentSolid }
                    Rectangle { x: parent.width * track.v - 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: bar.onVideo ? "white" : Theme.accentSolid }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        function go(x) { player.position = Math.max(0, Math.min(1, x / width)) * player.duration }
                        onPressed: m => go(m.x)
                        onPositionChanged: m => { if (pressed) go(m.x) }
                    }
                }
            }
        }

        // ── nombre, datos y acciones ──
        Item {
            id: footer
            x: Theme.space4 + Theme.space2
            anchors.top: stage.bottom; anchors.topMargin: Theme.space4
            width: parent.width - (Theme.space4 + Theme.space2) * 2
            height: 44
            Icon { id: fIcon; anchors { left: parent.left; verticalCenter: parent.verticalCenter } size: 36; themeName: win.kindIcon }
            Column {
                anchors { left: fIcon.right; leftMargin: Theme.space3; right: acts.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt { width: parent.width; text: win.fileName; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                Txt { width: parent.width; text: [win.kindName, win.kind === "image" && img.implicitWidth > 0 && win.dims !== "" ? win.dims : "", win.info].filter(x => x).join(" · "); color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
            }
            Row {
                id: acts
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                GlassButton { visible: win.trail.length > 0; anchors.verticalCenter: parent.verticalCenter; themeIcon: "go-previous-symbolic"; text: "Volver"; onClicked: win.back() }
                // anterior y siguiente de la carpeta
                Row {
                    visible: win.at >= 0 && win.around.length > 1
                    anchors.verticalCenter: parent.verticalCenter
                    component Step: Rectangle {
                        id: st
                        property int dir: 1
                        readonly property bool can: win.at + dir >= 0 && win.at + dir < win.around.length
                        width: 32; height: 32; radius: 16; color: sh.hovered && can ? Theme.hoverTint : "transparent"
                        Icon { anchors.centerIn: parent; tinted: true; color: Theme.textPrimary; size: 14; opacity: st.can ? 1 : 0.35; themeName: st.dir < 0 ? "go-previous-symbolic" : "go-next-symbolic" }
                        HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: win.step(st.dir) }
                        KeyArea { name: st.dir < 0 ? "Archivo anterior" : "Archivo siguiente"; onActivated: win.step(st.dir) }
                    }
                    Step { dir: -1 }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: (win.at + 1) + " de " + win.around.length; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                    Step { dir: 1 }
                }
                GlassButton { visible: win.kind === "text" && win.textBody.trim() !== ""; themeIcon: "help-about-symbolic"; text: "Preguntar a Ribbit"; onClicked: Ribbit.explain(win.textBody) }
                GlassButton { visible: win.kind !== "folder"; width: height; horizontalPadding: 0; themeIcon: "phone-symbolic"; label: "Compartir con el celular"; onClicked: Overlays.share(win.path) }
                // abre la carpeta con el archivo ya marcado; si Archivos no contesta, al menos la carpeta
                GlassButton { width: height; horizontalPadding: 0; themeIcon: "folder-open-symbolic"; label: "Ver en su carpeta"
                              onClicked: { Overlays.close(); Quickshell.execDetached(["sh", "-c", 'dbus-send --session --print-reply --dest=org.freedesktop.FileManager1 /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems array:string:"$1" string:"" >/dev/null 2>&1 || thunar "$(dirname -- "$2")"', "vista", Paths.url(win.path).replace(/,/g, "%2C"), win.path]) } }
                GlassButton { primary: true; text: "Abrir"; onClicked: win.openWith() }
            }
        }
    }
}
