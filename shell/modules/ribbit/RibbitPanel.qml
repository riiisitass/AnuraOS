import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Panel lateral de Ribbit AI (Figma Frame 36): a la derecha, entre la barra y el dock.
// Encabezado con orbe y estado, chat con burbujas y bloques de código, caja de envío.
OverlayWindow {
    id: win
    name: "ribbit-panel"

    onOpenChanged: { Ribbit.panelOpen = open; if (open) input.forceActiveFocus() }
    property int hist: -1                 // ↑/↓ recorren lo que ya preguntaste

    function submit() {
        const t = input.text.trim()
        if (!t) return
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
                // volver a preguntar lo último
                IslandButton {
                    visible: Ribbit.canRetry
                    onClicked: Ribbit.retry()
                    Icon { themeName: "view-refresh-symbolic"; size: 16 }
                }
                IslandButton {
                    visible: Ribbit.messages.count > 0
                    onClicked: Ribbit.clear()
                    Icon { name: "clear"; size: 16 }
                }
                // minimizar: se esconde y la conversación queda (vuelve con el botón de Ribbit o Super+A)
                IslandButton {
                    onClicked: Overlays.close()
                    Icon { themeName: "window-minimize-symbolic"; size: 16 }
                }
                // cerrar: además libera la memoria del modelo
                IslandButton {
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
            height: composer.y - y - Theme.space3
            clip: true
            spacing: Theme.space3
            boundsBehavior: Flickable.StopAtBounds
            model: Ribbit.messages
            onCountChanged: Qt.callLater(positionViewAtEnd)
            // la respuesta en vivo crece: se sigue el final mientras escribe
            onContentHeightChanged: if (Ribbit.streaming) Qt.callLater(positionViewAtEnd)
            // cada mensaje nuevo entra suave (solo opacidad y escala: baratas en llvmpipe)
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
            }

            delegate: ChatBubble {
                required property var model
                at: model.at ?? ""
                width: chat.width
                maxWidth: chat.width * 0.86
            }

            footer: Item {
                width: chat.width
                height: Ribbit.busy && !Ribbit.streaming ? 40 : 0
                visible: height > 0
                Row {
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
                    Txt { width: implicitWidth; text: "Ribbit está pensando…"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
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
                    text: "Pregunta lo que quieras sobre tu sistema. Los comandos que sugiera se pueden copiar o ejecutar en Kitty."
                    color: Theme.textSecondary
                }
                Item { width: 1; height: Theme.space2 }
                // ideas para empezar: al tocarlas quedan escritas en la caja, listas para enviar o editar
                Column {
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: ["¿Cuánto espacio libre tengo?", "Cómo instalo un programa", "Qué hace mi CPU ahora", "Cambia el fondo de pantalla"]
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
            TextInput {
                id: input
                anchors { left: parent.left; leftMargin: Theme.space4; right: send.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize + 1
                color: Theme.textPrimary
                selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                clip: true
                property int _len: 0
                onTextChanged: { Ribbit.typing = text.length > 0; if (text.length > _len) Ribbit.nudge(); _len = text.length }
                Keys.onReturnPressed: win.submit()
                Keys.onEnterPressed: win.submit()
                Keys.onUpPressed: { const s = Ribbit.sent; if (!s.length) return; win.hist = win.hist < 0 ? s.length - 1 : Math.max(0, win.hist - 1); text = s[win.hist]; cursorPosition = text.length }
                Keys.onDownPressed: { const s = Ribbit.sent; if (win.hist < 0) return; win.hist++; if (win.hist >= s.length) { win.hist = -1; text = "" } else text = s[win.hist]; cursorPosition = text.length }
                Keys.onEscapePressed: event => { if (Ribbit.busy) Ribbit.stop(); else event.accepted = false }
                Txt { anchors.fill: parent; visible: !input.text; text: Ribbit.busy ? "Esc para detener la respuesta" : "Escribe un mensaje…"; color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 1 }
            }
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
    }
}
