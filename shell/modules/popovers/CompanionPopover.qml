import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Conectar el celular: QR, permiso con número de 4 cifras y estado de la conexión.
OverlayWindow {
    id: win
    name: "companion"
    scrim: true
    onOpenChanged: {
        if (open) { if (Companion.running) qrImg.load(); else Companion.start() }
        else if (!Companion.connected) Companion.stop()      // sin nadie aprobado no queda nada abierto
    }
    Component.onCompleted: if (open && !Companion.running) Companion.start()
    Connections { target: Companion; function onQrReady() { qrImg.load() } }
    readonly property var ask: Companion.waiting[0] ?? null
    readonly property bool failed: !Companion.running && Companion.error !== ""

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
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.titleSize - 2; font.weight: Font.DemiBold
                      text: Companion.connected ? Companion.device + " conectado" : win.ask ? "¿Es tu celular?" : "Conectar el celular" }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary
                      text: Companion.connected ? "Puedes cerrar esta ventana. La conexión seguirá visible en la barra" : win.ask ? win.ask.dev + " quiere conectarse" : "Fotos, archivos, texto y música sin instalar nada" }
            }

            // permiso: el número tiene que ser el mismo que muestra el celular
            Column {
                visible: !Companion.connected && win.ask !== null
                width: parent.width; spacing: Theme.space4
                Rectangle {
                    width: parent.width; height: 112; radius: Theme.radiusMd; color: Theme.surfaceHigh
                    Txt { anchors.centerIn: parent; width: implicitWidth; text: win.ask ? win.ask.num.split("").join(" ") : ""; font.pixelSize: 46; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                      text: "Permite el acceso solo si el celular muestra este número" }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                    GlassButton { text: "Rechazar"; onClicked: Companion.deny(win.ask) }
                    GlassButton { primary: true; text: "Permitir"; onClicked: Companion.allow(win.ask) }
                }
            }

            // código QR
            Rectangle {
                visible: !Companion.connected && !win.ask
                anchors.horizontalCenter: parent.horizontalCenter
                width: 236; height: 236; radius: Theme.radiusMd
                color: win.failed ? Theme.surfaceHigh : "white"
                Image {
                    id: qrImg
                    function load() { source = ""; source = "file://" + Companion.qrFile }
                    anchors.fill: parent; anchors.margins: 10
                    smooth: false; cache: false; fillMode: Image.PreserveAspectFit
                    opacity: status === Image.Ready && !win.failed ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                }
                Column {
                    anchors.centerIn: parent; width: parent.width - Theme.space6; visible: win.failed; spacing: Theme.space2
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "dialog-warning-symbolic"; size: 28; opacity: 0.8 }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 4; text: Companion.error; color: Theme.textSecondary }
                }
            }
            Txt {
                visible: !Companion.connected && !win.ask && !win.failed
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                text: "Escanea el código con la cámara. Ambos dispositivos deben estar en la misma red Wi-Fi. Evita las redes públicas."
            }

            // conectado: lo que llegó
            Column {
                visible: Companion.connected
                width: parent.width; spacing: Theme.space2
                Rectangle {
                    width: parent.width; height: Companion.files > 0 ? 136 : 60; radius: Theme.radiusMd; color: Theme.surfaceHigh
                    Item {
                        width: parent.width; height: 60
                        Txt { anchors { left: parent.left; leftMargin: Theme.space4; right: showBtn.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                              text: Companion.files === 0 ? "No se han recibido archivos" : Companion.files === 1 ? "1 archivo recibido" : Companion.files + " archivos recibidos" }
                        GlassButton { id: showBtn; visible: Companion.files > 0; width: visible ? implicitWidth : 0; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                      text: "Mostrar"; onClicked: { Overlays.close(); Paths.reveal(Companion.recent[0]) } }
                    }
                    // lo último que llegó: un toque lo muestra en grande
                    Row {
                        x: Theme.space4; y: 60; spacing: Theme.space3
                        Repeater {
                            model: Companion.recent
                            Rectangle {
                                id: last
                                required property string modelData
                                width: 68; height: 64; radius: Theme.radiusSm; color: lastH.hovered ? Theme.hoverTint : "transparent"
                                FileMini { anchors.centerIn: parent; size: 52; path: last.modelData }
                                HoverHandler { id: lastH; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Overlays.quickLook(last.modelData) }
                                KeyArea { name: "Ver " + last.modelData.split("/").pop(); onActivated: Overlays.quickLook(last.modelData) }
                            }
                        }
                    }
                }
                Repeater {
                    model: Companion.texts
                    Rectangle {
                        required property string modelData
                        width: parent.width; height: 60; radius: Theme.radiusMd; color: Theme.surfaceHigh
                        Txt { anchors { left: parent.left; leftMargin: Theme.space4; right: tb.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                              textFormat: Text.PlainText; elide: Text.ElideRight; maximumLineCount: 1; text: modelData.trim().replace(/\s+/g, " ") }
                        Row {
                            id: tb
                            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } spacing: Theme.space1
                            GlassButton { visible: Companion.isLink(modelData); text: "Abrir"; onClicked: { Companion.openLink(modelData); Overlays.close() } }
                            GlassButton { text: "Copiar"; onClicked: { Companion.copy(modelData); Notifs.toast("Copiado", "", "edit-copy-symbolic") } }
                        }
                    }
                }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                      text: "Se cierra tras 5 minutos sin conexión o después de una hora" }
            }

            Row {
                visible: Companion.connected || !win.ask
                anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                GlassButton { visible: win.failed; primary: true; text: "Volver a intentar"; onClicked: Companion.start() }
                GlassButton { visible: Companion.url !== "" && !Companion.connected; themeIcon: "edit-copy-symbolic"; text: "Copiar enlace"; onClicked: { Companion.copy(Companion.url); Notifs.toast("Enlace copiado", "Ábrelo en el celular", "edit-copy-symbolic") } }
                GlassButton { visible: Companion.connected; danger: true; text: "Desconectar"; onClicked: { Companion.stop(); Overlays.close() } }
                GlassButton { text: "Cerrar"; onClicked: Overlays.close() }
            }
        }
    }
}
