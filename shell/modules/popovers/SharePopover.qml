import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Compartir por QR: un archivo queda disponible en la red local durante 5 minutos y el
// celular lo baja apuntando la cámara al código, sin instalar nada. Al cerrar la tarjeta
// se deja de compartir. Lo abren el clic derecho de Archivos y el aviso de una captura.
OverlayWindow {
    id: win
    name: "share"
    scrim: true

    required property string path
    readonly property string fileName: path.replace(/^.*\//, "")
    readonly property int minutes: 5
    property string url: ""
    property string error: ""
    property int downloads: 0
    property int left: minutes * 60
    readonly property string qrFile: Quickshell.env("XDG_RUNTIME_DIR") + "/anura-compartir-qr.png"

    // el servidor vive mientras la tarjeta está abierta
    function start() { url = ""; error = ""; downloads = 0; left = minutes * 60; qrImg.source = ""; if (server.running) server.again = true; else server.running = true }
    onOpenChanged: {
        if (open && path) start()
        else if (!open && server.running) server.signal(15)
    }
    Process {
        id: server
        property bool again: false      // se pidió otro archivo mientras el anterior se cerraba
        command: ["python3", Qt.resolvedUrl("../../services/compartir.py").toString().replace(/^file:\/\//, ""), win.path, String(win.minutes)]
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("url ")) { win.url = l.slice(4); qr.running = true }
                else if (l.startsWith("bajada ")) win.downloads++
                else if (l.startsWith("error ")) win.error = l.slice(6)
            }
        }
        onExited: if (again) { again = false; if (win.open) running = true } else if (win.open && !win.error) win.error = win.left <= 1 ? "El tiempo para compartir terminó" : "Se detuvo el uso compartido"
    }
    Process {
        id: qr
        command: ["qrencode", "-t", "PNG", "-s", "8", "-m", "2", "-o", win.qrFile, win.url]
        onExited: code => {
            if (code === 0) { qrImg.source = ""; qrImg.source = "file://" + win.qrFile }
            else win.error = "Se requiere qrencode para mostrar el código"
        }
    }
    Timer { interval: 1000; repeat: true; running: win.open && win.url !== "" && !win.error && win.left > 0; onTriggered: win.left-- }

    GlassPanel {
        id: card
        borderColor: Theme.panelBorder
        elevated: true
        blockInput: true
        radius: Theme.radiusLg + 4
        width: 400
        height: body.implicitHeight + Theme.space6 * 2
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        Column {
            id: body
            x: Theme.space6; y: Theme.space6
            width: parent.width - Theme.space6 * 2
            spacing: Theme.space4

            Column {
                width: parent.width
                spacing: 2
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Compartir con el celular"; font.pixelSize: Theme.titleSize - 2; font.weight: Font.DemiBold }
            }
            FileCard { width: parent.width; files: win.path ? [win.path] : [] }

            // el código sobre blanco (las cámaras lo leen mejor), con un aparecer suave
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 236; height: 236
                radius: Theme.radiusMd
                color: win.error ? Theme.surfaceHigh : "white"
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Image {
                    id: qrImg
                    anchors.fill: parent
                    anchors.margins: 10
                    smooth: false
                    cache: false
                    fillMode: Image.PreserveAspectFit
                    opacity: status === Image.Ready && !win.error ? 1 : 0
                    scale: opacity > 0.5 ? 1 : 0.92
                    Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                    Behavior on scale { SpringAnimation { spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.002 } }
                }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - Theme.space6
                    visible: win.error !== ""
                    spacing: Theme.space2
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "dialog-warning-symbolic"; size: 28; opacity: 0.8 }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 4; text: Companion.running ? "Hay un celular conectado para enviar archivos. Desconéctalo para compartir este archivo." : win.error; color: Theme.textSecondary }
                }
            }

            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                visible: !win.error
                text: win.url ? "Escanea el código con la cámara del celular. Ambos dispositivos deben estar en la misma red Wi-Fi." : "Preparando…"
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }

            // estado: tiempo que queda y descargas
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: win.url !== "" && !win.error
                spacing: Theme.space3
                Rectangle {
                    width: tl.implicitWidth + 28 + Theme.space4 * 2; height: 28; radius: 14
                    color: Theme.surfaceHigh
                    // el aro se vacía con el tiempo que queda
                    RingMeter { x: 6; anchors.verticalCenter: parent.verticalCenter; size: 16; line: 2; tint: Theme.accentPurple; value: win.left / (win.minutes * 60) }
                    Txt { id: tl; x: 30; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; font.features: { "tnum": 1 }
                          text: "Disponible " + Math.floor(win.left / 60) + ":" + String(win.left % 60).padStart(2, "0") }
                }
                Rectangle {
                    visible: win.downloads > 0
                    width: dl.implicitWidth + Theme.space4 * 2; height: 28; radius: 14
                    color: Theme.tonalContainer
                    id: got
                    Connections { target: win; function onDownloadsChanged() { if (win.downloads > 0) gotHop.restart() } }
                    Hop { id: gotHop; target: got }
                    Txt { id: dl; anchors.centerIn: parent; width: implicitWidth; color: Theme.inkOnTonal
                          text: win.downloads === 1 ? "Descargado 1 vez" : "Descargado " + win.downloads + " veces" }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space2
                GlassButton {
                    visible: win.url !== "" && !win.error
                    themeIcon: "edit-copy-symbolic"; text: "Copiar enlace"
                    onClicked: { Quickshell.execDetached(["wl-copy", win.url]); Notifs.toast("Enlace copiado", win.url, "edit-copy-symbolic") }
                }
                // el puerto es uno: con el celular conectado para mandar cosas, primero se cierra eso
                GlassButton { visible: win.error !== "" && Companion.running; primary: true; text: "Desconectar y compartir"; onClicked: { Companion.stop(); win.error = ""; retry.restart() } }
                GlassButton { visible: win.error !== "" && !Companion.running; themeIcon: "view-refresh-symbolic"; text: "Volver a intentar"; onClicked: win.start() }
                Timer { id: retry; interval: 700; onTriggered: win.start() }
                GlassButton {
                    primary: !win.error
                    text: win.error ? "Cerrar" : "Dejar de compartir"
                    onClicked: Overlays.close()
                }
            }
        }
    }
}
