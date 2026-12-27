import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Clic derecho › Convertir o achicar: un toque en lo que se necesita y queda una copia al lado del original.
OverlayWindow {
    id: win
    name: "convert"
    scrim: true
    readonly property var files: Overlays.convertFiles
    property string kind: ""          // foto | video | audio | mixto | nada
    readonly property var options: ({
        foto: [["Más liviana", "Hasta 1920 px · recomendado para compartir", ["foto", "jpg", "1920"], "zoom-out-symbolic"],
               ["JPG", "Compatible con todos los dispositivos", ["foto", "jpg", "0"], "image-x-generic-symbolic"],
               ["PNG", "Sin pérdida y con transparencia", ["foto", "png", "0"], "image-x-generic-symbolic"],
               ["WebP", "Menor tamaño con la misma calidad", ["foto", "webp", "0"], "image-x-generic-symbolic"]],
        video: [["Más liviano", "MP4 de hasta 1080p", ["video", "liviano"], "zoom-out-symbolic"],
                ["Para WhatsApp", "Menos de 16 MB", ["video", "whatsapp"], "phone-symbolic"],
                ["Para Discord", "Menos de 10 MB", ["video", "discord"], "document-send-symbolic"],
                ["Solo el sonido", "Extrae el audio en MP3", ["video", "mp3"], "audio-x-generic-symbolic"]],
        audio: [["MP3", "Compatible con todos los reproductores", ["audio", "mp3"], "audio-x-generic-symbolic"],
                ["Opus", "Reduce el tamaño al máximo", ["audio", "ogg"], "zoom-out-symbolic"],
                ["FLAC", "Sin pérdida", ["audio", "flac"], "audio-x-generic-symbolic"],
                ["WAV", "Para editar", ["audio", "wav"], "audio-x-generic-symbolic"]]
    })
    // no ofrece el formato que ya tiene; con varios, solo si lo tienen todos
    readonly property var offered: (options[kind] ?? []).filter(o => {
        const same = ({ jpg: /\.(jpe?g|jfif)$/i, png: /\.png$/i, webp: /\.webp$/i, mp3: /\.mp3$/i, ogg: /\.(ogg|opus|oga)$/i, flac: /\.flac$/i, wav: /\.wav$/i })[o[2][1]]
        return kind === "video" || !same || +o[2][2] > 0 || !files.every(f => same.test(f))
    })
    onOpenChanged: if (open && !Convert.busy) { kind = ""; probe.running = true }
    Process {
        id: probe
        running: true
        command: ["anura-convertir", "tipo"].concat(win.files)
        stdout: StdioCollector { onStreamFinished: win.kind = text.trim() || "nada" }
    }
    // al terminar avisa el toast (con «Al celular» y «Mostrar»): la tarjeta ya no hace falta
    Connections { target: Convert; function onBusyChanged() { if (!Convert.busy && win.open) Overlays.close() } }

    GlassPanel {
        borderColor: Theme.panelBorder
        elevated: true
        blockInput: true
        radius: Theme.radiusLg + 4
        width: 420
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
                width: parent.width; spacing: 2
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Convertir o reducir tamaño"; font.pixelSize: Theme.titleSize - 2; font.weight: Font.DemiBold }
            }
            FileCard { id: what; width: parent.width; files: win.files }
            Column {
                visible: !Convert.busy && win.kind in win.options
                width: parent.width; spacing: Theme.space2
                Repeater {
                    model: win.offered
                    Rectangle {
                        id: opt
                        required property var modelData
                        // ya cabe en WhatsApp o Discord
                        readonly property bool fits: win.files.length === 1 && what.bytes > 0 && what.bytes < (({ whatsapp: 16e6, discord: 10e6 })[modelData[2][1]] ?? 0)
                        KeyArea { name: opt.modelData[0]; onActivated: Convert.start(opt.modelData[2], win.files) }
                        width: parent.width; height: 60; radius: Theme.radiusMd
                        color: optTap.pressed ? Theme.pressTint : optHover.hovered ? Theme.surfaceHighest : Theme.surfaceHigh
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Rectangle {
                            id: optIc
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                            width: 36; height: 36; radius: 12; color: Theme.tonalContainer
                            Icon { anchors.centerIn: parent; themeName: opt.modelData[3]; size: 16; color: Theme.inkOnTonal; tinted: true }
                        }
                        Column {
                            opacity: opt.fits ? 0.6 : 1
                            anchors { left: optIc.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                            Txt { width: parent.width; text: opt.modelData[0]; font.weight: Font.DemiBold }
                            Txt { width: parent.width; text: opt.fits ? "El archivo ya tiene un tamaño menor" : opt.modelData[1]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                        }
                        HoverHandler { id: optHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: optTap; onTapped: Convert.start(opt.modelData[2], win.files) }
                    }
                }
            }
            Txt {
                visible: !Convert.busy && (win.kind === "mixto" || win.kind === "nada")
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary
                text: win.kind === "mixto" ? "Selecciona archivos del mismo tipo, como fotos, videos o audio." : "Este tipo de archivo no es compatible."
            }
            Column {
                visible: Convert.busy
                width: parent.width; spacing: Theme.space3
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: (Convert.total > 1 ? "Convirtiendo " + Math.min(Convert.total, Convert.count + 1) + " de " + Convert.total : "Convirtiendo…") + " · " + Convert.progress + " %"; font.features: { "tnum": 1 } }
                Rectangle {
                    width: parent.width; height: 6; radius: 3; color: Theme.hoverTint
                    Rectangle { height: 6; radius: 3; color: Theme.accentSolid; width: Math.max(6, parent.width * Convert.progress / 100); Behavior on width { NumberAnimation { duration: Motion.fast } } }
                }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; text: "Puedes cerrar esta ventana. Se te notificará al finalizar" }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                GlassButton { visible: Convert.busy; text: "Detener"; onClicked: { Convert.cancel(); Overlays.close() } }
                GlassButton { text: "Cerrar"; onClicked: Overlays.close() }
            }
            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; text: "El original no se modifica y el proceso se realiza en este equipo" }
        }
    }
}
