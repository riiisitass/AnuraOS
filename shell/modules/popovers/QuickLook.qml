import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Vista rápida (Espacio sobre un archivo del escritorio, o «Vista rápida» en Archivos):
// fotos, PDF (← y → pasan las páginas), texto, audio y video sin abrir una app. Espacio o Esc la
// cierran; Enter abre el archivo con su app. Nada queda corriendo al cerrarla.
OverlayWindow {
    id: win
    name: "quicklook"
    scrim: true

    required property string path
    readonly property string fileName: path.replace(/\/+$/, "").replace(/^.*\//, "")
    property string mime: ""
    property string kind: ""        // image | pdf | text | audio | video | folder | other
    property string info: ""        // tamaño · fecha (o elementos, en carpetas)
    property string textBody: ""
    property string pdfPng: ""
    property int pdfPage: 1
    property int pdfPages: 1
    readonly property string pdfOut: Quickshell.env("XDG_RUNTIME_DIR") + "/anura-vista"

    onOpenChanged: {
        if (open && path) { kind = ""; mime = ""; info = ""; textBody = ""; pdfPng = ""; pdfPage = 1; pdfPages = 1; probe.running = true }
        if (!open) player.stop()
    }
    function openWith() { Overlays.close(); Quickshell.execDetached(["xdg-open", path]) }
    onKeyPressed: event => {
        if (event.key === Qt.Key_Space) { Overlays.close(); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { openWith(); event.accepted = true }
        else if (kind === "pdf" && [Qt.Key_Left, Qt.Key_Up, Qt.Key_PageUp].includes(event.key)) { turn(-1); event.accepted = true }
        else if (kind === "pdf" && [Qt.Key_Right, Qt.Key_Down, Qt.Key_PageDown].includes(event.key)) { turn(1); event.accepted = true }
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
        command: ["sh", "-c", 'f="$1"; if [ -d "$f" ]; then echo "inode/directory"; echo "$(find "$f" -mindepth 1 -maxdepth 1 | wc -l)"; '
            + 'else file -b --mime-type -- "$f"; stat -c %s -- "$f"; fi; date -r "$f" "+%-d %b %Y, %H:%M"', "vista", win.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                win.mime = l[0] || ""
                const m = win.mime
                const n = parseInt(l[1] || "0")
                win.kind = m === "inode/directory" ? "folder"
                         : m.startsWith("image/") ? "image"
                         : m === "application/pdf" ? "pdf"
                         : m.startsWith("audio/") ? "audio"
                         : m.startsWith("video/") ? "video"
                         : m.startsWith("text/") || /json|xml|javascript|x-sh|x-shellscript|toml|yaml|x-empty/.test(m) ? "text"
                         : "other"
                win.info = (win.kind === "folder" ? (n === 1 ? "1 elemento" : n + " elementos") : win.human(n)) + (l[2] ? " · " + l[2] : "")
                if (win.kind === "text") reader.running = true
                else if (win.kind === "pdf") pdf.draw()
                else if (win.kind === "audio" || win.kind === "video") { player.source = Paths.url(win.path); player.play() }
            }
        }
    }
    function human(b) {
        if (b < 1024) return b + " B"
        const u = ["KB", "MB", "GB", "TB"]
        let i = -1
        do { b /= 1024; i++ } while (b >= 1024 && i < u.length - 1)
        return (b < 10 ? b.toFixed(1) : Math.round(b)).toString().replace(".", ",") + " " + u[i]
    }
    // texto: los primeros 64 KB, sin tocar el resto
    Process {
        id: reader
        command: ["head", "-c", "65536", "--", win.path]
        stdout: StdioCollector { onStreamFinished: win.textBody = text }
    }
    // PDF: la página a la vista como imagen, y cuántas tiene
    Process {
        id: pdf
        property int drawn: 0
        function draw() {
            drawn = win.pdfPage
            command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && pdftoppm -png -r 90 -f "$3" -l "$3" -singlefile -- "$1" "$2" && echo ok && pdfinfo -- "$1" 2>/dev/null | sed -n "s/^Pages: *//p"', "vista", win.path, win.pdfOut, String(drawn)]
            running = true
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                if (l[0] !== "ok") { win.kind = "other"; return }       // dañado o con contraseña: ficha simple
                if (+l[1] > 0) win.pdfPages = +l[1]
                win.pdfPng = "file://" + win.pdfOut + ".png?" + Date.now()
            }
        }
        onExited: if (win.pdfPage !== drawn) Qt.callLater(draw)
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
                                 : win.kind === "pdf" && page.implicitHeight > 0 ? page.implicitWidth / page.implicitHeight : 0
        width: Math.min(win.width - 160,
                        ar > 0 ? Math.max(460, Math.min(960, maxStageH * ar + Theme.space4 * 2))
                        : win.kind === "image" || win.kind === "video" || win.kind === "pdf" ? 960 : win.kind === "text" ? 760 : 460)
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
            height: win.kind === "image" ? Math.min(maxH, img.implicitHeight > 0 ? width * img.implicitHeight / img.implicitWidth : 360)
                  : win.kind === "pdf" ? Math.min(maxH, page.implicitHeight > 0 ? width * page.implicitHeight / page.implicitWidth : 480)
                  : win.kind === "video" ? Math.min(maxH, width * 9 / 16)
                  : win.kind === "text" ? Math.min(maxH, Math.max(160, body.paintedHeight + Theme.space4 * 2))
                  : win.kind === "audio" ? 250
                  : 220

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: Theme.sunken(0.28)
                visible: win.kind !== "image" && win.kind !== "pdf"
            }
            Image {
                id: img
                anchors.fill: parent
                visible: win.kind === "image"
                source: win.kind === "image" ? Paths.url(win.path) : ""
                sourceSize.width: 1600
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                onStatusChanged: if (status === Image.Error) win.kind = "other"      // formato que no se puede mostrar: ficha simple
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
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
            VideoOutput {
                id: video
                anchors.fill: parent
                anchors.margins: 1
                visible: win.kind === "video"
            }
            Flickable {
                anchors.fill: parent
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
                    text: win.textBody
                    color: Theme.textPrimary
                    selectionColor: Qt.alpha(Theme.accentPurple, 0.45)
                    font.family: "monospace"
                    font.pixelSize: Theme.bodySize - 1
                }
            }
            // carpeta, audio y lo demás: ícono grande; el audio, con su barra de avance
            Column {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: win.kind === "audio" ? -26 : 0   // deja lugar al botón de reproducir
                width: parent.width - Theme.space6 * 2
                visible: win.kind === "folder" || win.kind === "audio" || win.kind === "other" || win.kind === ""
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
                Rectangle {
                    visible: win.kind === "audio"
                    width: parent.width; height: 4; radius: 2
                    color: Theme.hoverTint
                    Rectangle {
                        width: player.duration > 0 ? parent.width * player.position / player.duration : 0
                        height: parent.height; radius: 2
                        color: Theme.accentPurple
                    }
                }
            }
            // play / pausa para audio y video
            Rectangle {
                visible: win.kind === "audio" || win.kind === "video"
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.space4 }
                width: 44; height: 44; radius: 22
                color: playArea.containsMouse ? Qt.rgba(0, 0, 0, 0.7) : Qt.rgba(0, 0, 0, 0.5)
                Icon {
                    anchors.centerIn: parent; size: 18; color: "white"
                    themeName: player.playbackState === MediaPlayer.PlayingState ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                }
                MouseArea { id: playArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play() }
            }
        }

        // ── nombre, datos y acciones ──
        Item {
            id: footer
            x: Theme.space4 + Theme.space2
            anchors.top: stage.bottom; anchors.topMargin: Theme.space4
            width: parent.width - (Theme.space4 + Theme.space2) * 2
            height: 44
            Column {
                anchors { left: parent.left; right: acts.left; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt { width: parent.width; text: win.fileName; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                Txt { width: parent.width; text: win.info; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            }
            Row {
                id: acts
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                GlassButton { visible: win.kind === "text" && win.textBody.trim() !== ""; themeIcon: "help-about-symbolic"; text: "Preguntar a Ribbit"; onClicked: Ribbit.explain(win.textBody) }
                GlassButton { themeIcon: "folder-open-symbolic"; text: "Mostrar en la carpeta"
                              onClicked: { Overlays.close(); Quickshell.execDetached(["thunar", win.path.replace(/\/[^\/]*\/?$/, "") || "/"]) } }
                GlassButton { primary: true; text: "Abrir"; onClicked: win.openWith() }
            }
        }
    }
}
