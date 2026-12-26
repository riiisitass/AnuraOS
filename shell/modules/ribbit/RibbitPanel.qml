import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Panel lateral de Ribbit AI (Figma Frame 36): a la derecha, entre la barra y el dock.
// Encabezado con orbe y estado, chat con burbujas y bloques de código, caja de envío.
OverlayWindow {
    id: win
    name: "ribbit-panel"

    onOpenChanged: {
        Ribbit.panelOpen = open
        if (open) { input.forceActiveFocus(); takeDraft(); if (pinned) layerKeys.take(); return }
        Voice.cancel()                     // cerrado no se sigue oyendo
        if (input.text.trim()) { Ribbit.draft = input.text; input.text = "" }
    }
    // lo que quedó a medio escribir (al cerrar, en la cápsula o dictado mientras respondía)
    function takeDraft() { if (!Ribbit.draft) return; input.text = Ribbit.draft; Ribbit.draft = ""; input.cursorPosition = input.text.length }
    Connections { target: Ribbit; function onDraftChanged() { if (win.open) win.takeDraft() } }
    // fijado: el panel se queda a un lado y se puede seguir usando lo demás (y arrastrarle archivos)
    property bool pinned: Ribbit.panelPinned
    onPinnedChanged: if (pinned && open) layerKeys.take()
    dismissable: true
    mask: Region { x: win.pinned ? panel.x : 0; y: win.pinned ? panel.y : win.topZone; width: win.pinned ? panel.width : win.width; height: win.pinned ? panel.height : Math.max(0, win.height - win.topZone - win.bottomZone) }
    WlrLayershell.keyboardFocus: !win.open ? WlrKeyboardFocus.None : win.pinned ? layerKeys.mode : WlrKeyboardFocus.Exclusive
    property int hist: -1                 // ↑/↓ recorren lo que ya preguntaste

    function submit() {
        const t = input.text.trim()
        if (!t || Ribbit.busy) return      // mientras responde, lo escrito espera en la caja
        input.text = ""
        hist = -1
        Ribbit.send(t)
    }

    GlassPanel {
        id: panel
        elevated: true
        blockInput: true
        // cristal ahumado como el resto del escritorio
        tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
        borderColor: Theme.smokeBorder
        veil: Prefs.blurIslands
        radius: Theme.radiusLg
        width: 380
        y: win.topZone + Theme.space2
        height: win.height - y - win.bottomZone - Theme.space2
        x: win.width - width - Theme.barMargin + (win.shown ? 0 : width / 3)
        opacity: win.shown ? 1 : 0
        Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.25 } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // ── Encabezado ──
        Item {
            id: head
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            height: Theme.orbPanel

            RibbitOrb { id: orb; size: Theme.orbPanel; state: Ribbit.orbState; talking: Ribbit.talking; interactive: true }
            Column {
                anchors { left: orb.right; leftMargin: Theme.space3; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space1
                Txt { id: title; width: parent.width - closeBtn.width; text: "Ribbit AI"; font.pixelSize: Theme.titleSize - 4; font.weight: Font.DemiBold }
                Row {
                    spacing: Theme.space1
                    Repeater {
                        model: [
                            { t: Ribbit.statusLabel, c: Ribbit.online ? Theme.success : Theme.warning },
                            { t: Ribbit.modelLabel, c: Theme.accentPurple },
                            Ribbit.online ? { t: Ribbit.ramGb > 0.05 ? "En RAM · " + Ribbit.ramGb.toLocaleString(Qt.locale("es_CL"), "f", 1) + " GB" : "Fuera de la RAM", c: Ribbit.ramGb > 0.05 ? Theme.warning : Theme.textSecondary } : null
                        ].filter(m => m)
                        Rectangle {
                            required property var modelData
                            // las tres caben con aire hasta el borde; un modelo de nombre largo se recorta
                            width: pt.width + 10; height: 20
                            radius: 10
                            color: Qt.alpha(modelData.c, 0.2)
                            Txt { id: pt; anchors.centerIn: parent; width: Math.min(implicitWidth, 92); elide: Text.ElideRight; text: modelData.t; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                        }
                    }
                }
            }
            Row {
                id: closeBtn
                // a la altura del título: las etiquetas de abajo ocupan todo el ancho
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -12 }
                IslandButton {
                    label: "Conversaciones guardadas"
                    onClicked: saved.on = !saved.on
                    Icon { themeName: "view-list-symbolic"; size: 16; tinted: true; color: saved.on ? Theme.accentPurple : Theme.textPrimary }
                }
                IslandButton {
                    label: win.pinned ? "Soltar el panel" : "Dejar el panel fijo a un lado"
                    onClicked: Ribbit.panelPinned = !Ribbit.panelPinned
                    Rectangle { width: 26; height: 26; radius: 13; color: win.pinned ? Theme.accentPurple : "transparent"
                        Icon { anchors.centerIn: parent; name: "pin"; size: 16; tinted: true; color: win.pinned ? "white" : Theme.textPrimary } }
                }
                // minimizar: se esconde y la conversación queda (vuelve con el botón de Ribbit o Super+A)
                IslandButton {
                    label: "Minimizar"
                    onClicked: Overlays.close()
                    Icon { themeName: "window-minimize-symbolic"; size: 16 }
                }
                // cerrar: además libera la memoria del modelo
                IslandButton {
                    label: "Cerrar y liberar la memoria"
                    onClicked: { Ribbit.unload(); Overlays.close() }
                    Icon { name: "close"; size: 16 }
                }
            }
        }

        Rectangle { x: Theme.space4; y: head.y + head.height + Theme.space3; width: parent.width - Theme.space4 * 2; height: 1; color: Theme.dividerColor }

        // ── Chat ──
        ListView {
            id: chat
            x: Theme.space4
            y: head.y + head.height + Theme.space3 * 2
            width: parent.width - Theme.space4 * 2
            height: docCard.y - y - (docCard.on ? Theme.space2 : Theme.space3)
            clip: true
            spacing: Theme.space3
            boundsBehavior: Flickable.StopAtBounds
            model: Ribbit.messages
            // si subes a leer algo mientras responde, no te devuelve al final
            property bool follow: true
            onMovementStarted: follow = false
            onMovementEnded: follow = atYEnd
            onCountChanged: { follow = true; Qt.callLater(positionViewAtEnd) }
            // la respuesta en vivo crece: se sigue el final mientras escribe
            onContentHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
            onHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)      // aparece la tarjeta del archivo
            // cada mensaje nuevo entra suave (solo opacidad y escala: baratas en llvmpipe)
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
            }

            delegate: ChatBubble {
                required property var model
                at: model.at ?? ""; file: model.file ?? ""; action: model.action ?? ""
                width: chat.width
                maxWidth: chat.width * 0.86
            }

            footer: Item {
                width: chat.width
                height: Ribbit.busy && !Ribbit.streaming ? 40 : again.visible ? 44 : 0
                visible: height > 0
                // después de la última respuesta: repetirla o empezar de nuevo
                Row {
                    id: again
                    visible: !Ribbit.busy && Ribbit.messages.count > 0
                    y: Theme.space3; spacing: Theme.space1 + 2
                    GlassButton { visible: Ribbit.canRetry; height: 28; horizontalPadding: Theme.space3; text: "Otra respuesta"; icon: "refresh"; onClicked: Ribbit.retry() }
                    GlassButton { height: 28; horizontalPadding: Theme.space3; text: "Nueva conversación"; icon: "clear"; onClicked: Ribbit.clear() }
                }
                Row {
                    visible: Ribbit.busy && !Ribbit.streaming
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: Theme.space2
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: 7; height: 7; radius: 3.5
                            color: Theme.accentPurple
                            SequentialAnimation on opacity {
                                running: Ribbit.busy && !Ribbit.streaming && win.shown     // con la respuesta ya saliendo no se ven
                                loops: Animation.Infinite
                                PauseAnimation { duration: index * 140 }
                                NumberAnimation { to: 0.25; duration: Motion.ambient }
                                NumberAnimation { to: 1.0; duration: Motion.ambient }
                                PauseAnimation { duration: (2 - index) * 140 }
                            }
                        }
                    }
                    Txt { width: implicitWidth; text: Ribbit.stage !== "" ? Ribbit.stage + "…" : "Ribbit está pensando…"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                }
            }

            // Estado vacío
            Column {
                anchors.centerIn: parent
                width: parent.width - Theme.space6
                spacing: Theme.space2
                visible: Ribbit.messages.count === 0 && !Ribbit.busy
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "¿En qué te ayudo?"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 3
                    text: "Pregunta lo que quieras o suéltame un archivo para leerlo. Todo se queda en este equipo."
                    color: Theme.textSecondary
                }
                Item { width: 1; height: Theme.space2 }
                // ideas para empezar: al tocarlas quedan escritas en la caja, listas para enviar o editar
                Column {
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: ["¿Cuánto espacio libre tengo?", "Cómo instalo un programa", "Resume lo que hay en mi pantalla", "Cambia el fondo de pantalla"]
                        Rectangle {
                            required property string modelData
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: sgT.implicitWidth + 24; height: 32; radius: 16
                            color: sgM.containsMouse ? Theme.pressTint : Theme.hoverTint
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            border.width: 1; border.color: "transparent"
                            Txt { id: sgT; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1 }
                            MouseArea { id: sgM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { input.text = modelData; input.cursorPosition = input.text.length; input.forceActiveFocus() } }
                        }
                    }
                }
            }
        }

        ChatList {
            id: saved
            property bool on: false
            visible: on
            anchors.fill: chat
            onDone: { on = false; input.forceActiveFocus() }
            Connections { target: win; function onShownChanged() { if (!win.shown) saved.on = false } }
        }

        DocCard {
            id: docCard
            x: Theme.space4; width: parent.width - Theme.space4 * 2
            y: composer.y - height - (on ? Theme.space2 : 0)
        }

        // ── Caja de envío ──
        Item {
            id: composer
            x: Theme.space4
            width: parent.width - Theme.space4 * 2
            height: 48
            y: parent.height - height - Theme.space4

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusFull
                color: Theme.surfaceHigh
                border.width: 1
                border.color: input.activeFocus ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.innerBorder
            }
            IslandButton {
                id: clip
                anchors { left: parent.left; leftMargin: 5; verticalCenter: parent.verticalCenter }
                label: "Elegir un archivo para que Ribbit lo lea"
                onClicked: chooser.pick()
                Icon { themeName: "mail-attachment-symbolic"; size: 17 }
            }
            TextInput {
                id: input
                anchors { left: clip.right; leftMargin: Theme.space1; right: mic.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                opacity: wave.visible ? 0 : 1
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize + 1
                color: Theme.textPrimary
                selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                clip: true
                property int _len: 0
                onTextChanged: { Ribbit.typing = text.length > 0; if (text.length > _len) Ribbit.nudge(); _len = text.length }
                Keys.onReturnPressed: Voice.listening ? Voice.toggle() : win.submit()
                Keys.onEnterPressed: Voice.listening ? Voice.toggle() : win.submit()
                Keys.onUpPressed: { const s = Ribbit.sent; if (!s.length) return; win.hist = win.hist < 0 ? s.length - 1 : Math.max(0, win.hist - 1); text = s[win.hist]; cursorPosition = text.length }
                Keys.onDownPressed: { const s = Ribbit.sent; if (win.hist < 0) return; win.hist++; if (win.hist >= s.length) { win.hist = -1; text = "" } else text = s[win.hist]; cursorPosition = text.length }
                Keys.onEscapePressed: event => { if (Voice.active) Voice.cancel(); else if (Ribbit.busy) Ribbit.stop(); else event.accepted = false }
                Txt { anchors.fill: parent; visible: !input.text; text: Ribbit.busy ? "Esc para detener la respuesta" : Doc.ready ? "Pregunta sobre el archivo…" : "Escribe un mensaje…"; color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 1 }
            }
            MicWave { id: wave; anchors { left: clip.right; leftMargin: Theme.space1; right: mic.left; rightMargin: Theme.space2; top: parent.top; bottom: parent.bottom } }
            MicButton { id: mic; anchors { right: send.left; rightMargin: 2; verticalCenter: parent.verticalCenter } }
            Rectangle {
                id: send
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                width: 38; height: 38; radius: 19
                opacity: Ribbit.busy || input.text.trim() ? 1 : 0.45
                scale: st.pressed ? 0.92 : 1
                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                // mientras responde, el botón detiene
                Icon { anchors.centerIn: parent; themeName: Ribbit.busy ? "media-playback-stop-symbolic" : "go-up-symbolic"; size: Ribbit.busy ? 15 : 18; color: "white" }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { id: st; onTapped: Ribbit.busy ? Ribbit.stop() : win.submit() }
            }
        }

        // ── Soltar un archivo en cualquier parte del panel ──
        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: d => { Doc.offered = d.hasUrls; d.accept(Qt.CopyAction) }
            onExited: Doc.offered = false
            onDropped: d => { Doc.offered = false; d.accept(Qt.CopyAction); Doc.drop(d.urls, "") }
        }
        Rectangle {
            anchors { fill: parent; margins: Theme.space2 }
            visible: opacity > 0
            opacity: Doc.offered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            radius: Theme.radiusLg - Theme.space2
            color: Qt.alpha(Theme.isDark ? "#0B1220" : "#EAF1FC", 0.985)
            border.width: 2; border.color: Theme.accentPurple
            Column {
                anchors.centerIn: parent; spacing: Theme.space3; width: parent.width - Theme.space6
                RibbitOrb { anchors.horizontalCenter: parent.horizontalCenter; size: 116; state: "escuchando"; still: !Doc.offered; gazeY: -0.3 }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Suéltalo aquí"; font.pixelSize: Theme.titleSize - 4; font.weight: Font.DemiBold }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; text: "PDF, Word, texto, código o una foto con letras"; color: Theme.textSecondary }
            }
        }
    }

    // el selector es una ventana normal: el panel se aparta mientras tanto y vuelve al elegir
    Process {
        id: chooser
        function pick() { win.working = true; Overlays.close(); running = true }
        command: ["zenity", "--file-selection", "--title=Elige un archivo para Ribbit"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Doc.open(p, ""); Overlays.open("ribbit-panel") } }
        onExited: win.working = false
    }
    LayerKeys { id: layerKeys; enabled: win.pinned }
}
