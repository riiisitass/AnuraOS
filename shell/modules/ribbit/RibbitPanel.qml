import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"
import "Ideas.js" as Ideas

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

    readonly property bool blank: Ribbit.messages.count === 0 && !Ribbit.busy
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
        borderColor: Theme.panelBorder
        veil: Prefs.blurIslands
        radius: Theme.radiusLg
        width: 380
        y: win.topZone + Theme.space2
        height: win.height - y - win.bottomZone - Theme.space2
        x: win.width - width - Theme.barMargin + (win.shown ? 0 : 16)
        scale: win.shown ? 1 : 0.98
        opacity: win.shown ? 1 : 0
        Behavior on x { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on opacity { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        // ── Encabezado ──
        Item {
            id: head
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            height: Theme.orbPanel

            // sin conversación Ribbit está en grande más abajo; al empezar sube aquí
            RibbitOrb {
                id: orb; size: Theme.orbPanel; state: Ribbit.orbState; talking: Ribbit.talking; interactive: true
                visible: scale > 0.02; scale: win.blank ? 0 : 1
                Behavior on scale { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.005 } }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                x: win.blank ? 0 : orb.width + Theme.space3; width: parent.width - x
                Behavior on x { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                spacing: Theme.space1
                Txt { id: title; width: parent.width - closeBtn.width; text: "Ribbit AI"; font.pixelSize: Theme.titleSize - 4; font.weight: Font.DemiBold }
                // cómo está, en palabras de todos, sin nombres de modelos
                Row {
                    spacing: Theme.space2
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: Ribbit.busy ? Theme.accentPurple : Ribbit.online ? Theme.success : Theme.warning
                        Behavior on color { ColorAnimation { duration: Motion.ambient } }
                    }
                    Txt {
                        width: Math.min(implicitWidth, head.width - orb.width - Theme.space6); elide: Text.ElideRight
                        text: Ribbit.busy ? (Ribbit.stage !== "" ? Ribbit.stage + "…" : Ribbit.streaming ? "Escribiendo…" : Ribbit.starting ? "Despertando…" : "Pensando…")
                            : Ribbit.online ? "Funciona en este equipo" + (Ribbit.ramGb > 0.05 ? " · usa " + Ribbit.ramGb.toLocaleString(Qt.locale("es_CL"), "f", 1) + " GB de memoria" : "")
                            : Ribbit.engine ? "En reposo" : "Motor de IA no instalado"
                        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                    }
                    // antes solo lo decía: había que escribirle algo para que ofreciera instalarlo
                    Txt {
                        visible: !Ribbit.online && !Ribbit.engine && !Ribbit.busy
                        width: implicitWidth; text: "Instalar"; font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold
                        color: Theme.isDark ? Theme.accentCyan : Theme.accentSolid; font.underline: insH.hovered
                        HoverHandler { id: insH; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Ribbit.installEngine() }
                        KeyArea { name: "Instalar el motor de Ribbit"; role: Accessible.Button; onActivated: Ribbit.installEngine() }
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
                    label: win.pinned ? "Soltar el panel" : "Fijar el panel a un lado"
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
            onContentYChanged: if (thumb.held) follow = atYEnd      // también al arrastrar la barra
            onCountChanged: { follow = true; Qt.callLater(positionViewAtEnd) }
            // la respuesta en vivo crece: se sigue el final mientras escribe
            onContentHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
            onHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)      // aparece la tarjeta del archivo
            // cada mensaje nuevo entra suave (solo opacidad y escala: baratas en llvmpipe)
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                NumberAnimation { property: "scale"; from: Prefs.calm ? 1 : 0.9; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
            }

            delegate: ChatBubble {
                required property var model
                at: model.at ?? ""; file: model.file ?? ""; action: model.action ?? ""; last: model.index === Ribbit.messages.count - 1
                onHeightChanged: if (!last) Qt.callLater(chat.forceLayout)      // al irse sus frases quedaba un hueco
                width: chat.width
                maxWidth: chat.width * 0.86
            }

            footer: Item {
                width: chat.width
                height: Ribbit.busy ? (Ribbit.streaming ? 0 : 40) : Ribbit.messages.count > 0 ? 44 : 0
                visible: height > 0
                // después de la última respuesta: repetirla o empezar de nuevo
                Row {
                    id: again
                    visible: !Ribbit.busy && Ribbit.messages.count > 0
                    y: Theme.space3; spacing: Theme.space1 + 2
                    GlassButton { visible: Ribbit.canRetry && (Ribbit.online || Ribbit.engine); height: 28; horizontalPadding: Theme.space3; text: "Otra respuesta"; icon: "refresh"; onClicked: Ribbit.retry() }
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
                            width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter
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
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Ribbit.stage !== "" ? Ribbit.stage + "…" : "Ribbit está pensando…"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                }
            }

            // Estado vacío: Ribbit en grande, y sus ideas entran una tras otra
            Column {
                id: hello
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.space2
                visible: win.blank
                property int hour: 12
                property int turn: 0
                Connections { target: win; function onOpenChanged() { if (win.open) { hello.hour = new Date().getHours(); if (win.blank) hello.turn++ } } }
                RibbitOrb {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: chat.height < 480 ? 88 : 128
                    state: Ribbit.orbState; talking: Ribbit.talking; interactive: true; still: !win.shown || !hello.visible
                }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Ideas.hello(hello.hour) + ". ¿En qué te ayudo?"; font.pixelSize: Theme.bodySize + 5; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width - Theme.space6; anchors.horizontalCenter: parent.horizontalCenter; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 3
                    text: Ribbit.online || Ribbit.engine ? "Pregunta lo que quieras o suéltame un archivo para leerlo. Todo se queda en este equipo."
                                                         : "Abro apps, cambio ajustes y te recuerdo cosas. Con mi motor de IA también converso y leo archivos."
                    color: Theme.textSecondary
                }
                Item { width: 1; height: Theme.space2 }
                Repeater {
                    model: docCard.on ? [] : Ideas.list(Ribbit.online, hello.turn, { battery: SystemStatus.hasBattery, dark: Theme.isDark, light: SystemStatus.hasBacklight })      // con un archivo abierto mandan los botones de su tarjeta
                    Rectangle {
                        id: idea
                        required property var modelData
                        required property int index
                        property bool here: win.shown && win.blank
                        width: parent.width; height: 44; radius: Theme.radiusMd
                        color: im.pressed ? Theme.pressTint : im.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        opacity: here ? 1 : 0
                        transform: Translate { y: idea.here ? 0 : 12; Behavior on y { enabled: idea.here && !Prefs.calm; SequentialAnimation { PauseAnimation { duration: 60 + idea.index * 45 } NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } } } }
                        Behavior on opacity { enabled: idea.here && !Prefs.calm; SequentialAnimation { PauseAnimation { duration: 60 + idea.index * 45 } NumberAnimation { duration: Motion.ambient } } }
                        Icon { id: ii; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: idea.modelData.i; size: 16; tinted: true; color: Theme.isDark ? Theme.accentCyan : Theme.accentSolid }
                        Txt { anchors { left: ii.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } text: idea.modelData.t }
                        MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Ribbit.send(idea.modelData.t) }
                        KeyArea { name: idea.modelData.t; radius: idea.radius; onActivated: Ribbit.send(idea.modelData.t) }
                    }
                }
            }
        }
        ScrollThumb { id: thumb; flick: chat; visible: !saved.on && !win.blank && chat.contentHeight > chat.height + 8; anchors { right: parent.right; rightMargin: Theme.space1 } }
        // subiste a leer algo: un toque vuelve a lo último
        Rectangle {
            readonly property bool on: !chat.follow && !chat.atYEnd && !saved.on && !win.blank
            anchors.horizontalCenter: parent.horizontalCenter
            y: chat.y + chat.height - height - Theme.space2
            width: 36; height: 36; radius: 18
            color: Theme.accentSolid
            visible: scale > 0.02; scale: on ? 1 : 0
            Behavior on scale { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.005 } }
            Icon { anchors.centerIn: parent; themeName: "go-down-symbolic"; size: 16; tinted: true; color: "white" }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { chat.follow = true; chat.positionViewAtEnd() } }
            Accessible.role: Accessible.Button; Accessible.name: "Ir a lo último"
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
            // crece con lo que escribes, hasta cinco líneas
            height: Math.max(48, Math.min(input.contentHeight, 90) + 28)
            Behavior on height { enabled: win.shown && !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            y: parent.height - height - Theme.space4

            Rectangle {
                anchors.fill: parent
                radius: 24
                color: Theme.surfaceHigh
                border.width: 1
                border.color: input.activeFocus ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.innerBorder
            }
            IslandButton {
                id: clip
                anchors { left: parent.left; leftMargin: 5; bottom: parent.bottom; bottomMargin: 6 }
                label: "Elegir un archivo para que Ribbit lo lea"
                onClicked: chooser.pick()
                Icon { themeName: "mail-attachment-symbolic"; size: 17 }
            }
            Flickable {
                id: typed
                anchors { left: clip.right; leftMargin: Theme.space1; right: mic.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                height: Math.min(input.contentHeight, 90)
                contentHeight: input.contentHeight; clip: true
                boundsBehavior: Flickable.StopAtBounds
                opacity: wave.visible ? 0 : 1
                function chase() { const r = input.cursorRectangle; if (r.y < contentY) contentY = r.y; else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height }
                onHeightChanged: chase()
                TextEdit {
                    id: input
                    width: typed.width
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.bodySize + 1
                    color: Theme.textPrimary
                    selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                    property int _len: 0
                    onCursorRectangleChanged: typed.chase()
                    onTextChanged: { Ribbit.typing = text.length > 0; if (text.length > _len) Ribbit.nudge(); _len = text.length }
                    // Enter envía; Mayús + Enter baja de línea
                    function enter(event) { if (event.modifiers & Qt.ShiftModifier) { event.accepted = false; return } Voice.listening ? Voice.toggle() : win.submit() }
                    Keys.onReturnPressed: event => enter(event)
                    Keys.onEnterPressed: event => enter(event)
                    Keys.onTabPressed: nextItemInFocusChain(true).forceActiveFocus()
                    Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus()
                    // con algo tuyo a medio escribir, las flechas mueven el cursor entre líneas
                    Keys.onUpPressed: event => { const s = Ribbit.sent; if (!s.length || (text && win.hist < 0)) { event.accepted = false; return } win.hist = win.hist < 0 ? s.length - 1 : Math.max(0, win.hist - 1); text = s[win.hist]; cursorPosition = text.length }
                    Keys.onDownPressed: event => { const s = Ribbit.sent; if (win.hist < 0) { event.accepted = false; return } win.hist++; if (win.hist >= s.length) { win.hist = -1; text = "" } else text = s[win.hist]; cursorPosition = text.length }
                    Keys.onEscapePressed: event => { if (Voice.active) Voice.cancel(); else if (Ribbit.busy) Ribbit.stop(); else event.accepted = false }
                }
                Txt { width: typed.width; visible: !input.text; text: Ribbit.busy ? "Esc para detener la respuesta" : Doc.ready ? "Pregunta sobre el archivo…" : "Escribe un mensaje…"; color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 1 }
            }
            MicWave { id: wave; anchors { left: clip.right; leftMargin: Theme.space1; right: mic.left; rightMargin: Theme.space2; top: parent.top; bottom: parent.bottom } }
            MicButton { id: mic; anchors { right: send.left; rightMargin: 2; bottom: send.bottom } }
            SendButton {
                id: send
                anchors { right: parent.right; rightMargin: 5; bottom: parent.bottom; bottomMargin: 5 }
                stops: true; ready: input.text.trim() !== ""
                onClicked: Ribbit.busy ? Ribbit.stop() : win.submit()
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
