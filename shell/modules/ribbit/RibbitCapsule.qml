import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Cápsula de Ribbit AI (Figma Frame 36): flota justo encima del dock.
// Orbe a la izquierda, campo de texto al centro, expandir y enviar a la derecha.
// Enviar abre el panel lateral con la conversación.
OverlayWindow {
    id: win
    name: "ribbit-capsule"

    onOpenChanged: if (open) {
        input.text = Ribbit.draft
        Ribbit.draft = ""
        input.forceActiveFocus()
    } else if (input.text.trim()) { Ribbit.draft = input.text; input.text = "" }

    function submit() {
        const t = input.text.trim()
        if (!t) return
        input.text = ""
        Ribbit.send(t)
        Overlays.open("ribbit-panel")
    }

    GlassPanel {
        id: capsule
        elevated: true
        blockInput: true
        radius: Theme.radiusFull
        width: Math.min(620, win.width - Theme.space6 * 2)
        height: 60
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.height - win.bottomZone - height - Theme.space4 + (win.shown ? 0 : 16)
        opacity: win.shown ? 1 : 0
        Behavior on y { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // si ya hay una conversación, una píldora encima la retoma en el panel
        Rectangle {
            visible: Ribbit.messages.count > 0
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top; bottomMargin: Theme.space2 }
            width: rcRow.implicitWidth + 24; height: 30; radius: 15
            color: rcM.containsMouse ? Theme.pressTint : Theme.glassElevated
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            border.width: 1; border.color: "transparent"
            Row {
                id: rcRow; anchors.centerIn: parent; spacing: Theme.space2
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "mail-reply-sender-symbolic"; size: 14 }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; font.pixelSize: Theme.labelSize + 1
                      text: "Seguir la conversación · " + Ribbit.messages.count + (Ribbit.messages.count === 1 ? " mensaje" : " mensajes") }
            }
            MouseArea { id: rcM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Overlays.open("ribbit-panel") }
        }

        RibbitOrb {
            id: orb
            anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter }
            size: Theme.orbCapsule
            state: Ribbit.orbState; talking: Ribbit.talking; interactive: true
        }

        TextInput {
            id: input
            anchors { left: orb.right; leftMargin: Theme.space3; right: actions.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            font.family: Theme.fontUi
            font.pixelSize: Theme.bodySize + 2
            color: Theme.textPrimary
            selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
            clip: true
            opacity: wave.visible ? 0 : 1
            Keys.onEscapePressed: event => { if (Voice.active) Voice.cancel(); else event.accepted = false }
            property int _len: 0
            onTextChanged: { Ribbit.typing = text.length > 0; if (text.length > _len) Ribbit.nudge(); _len = text.length }
            Keys.onUpPressed: { const s = Ribbit.sent; if (s.length && !text) { text = s[s.length - 1]; cursorPosition = text.length } }
            Keys.onReturnPressed: Voice.listening ? Voice.toggle() : win.submit()
            Keys.onEnterPressed: Voice.listening ? Voice.toggle() : win.submit()
            Txt {
                anchors.fill: parent
                visible: !input.text
                text: "Pregúntale a Ribbit o ejecuta una acción…"
                color: Theme.textSecondary
                font.pixelSize: Theme.bodySize + 2
            }
        }

        MicWave { id: wave; anchors { left: orb.right; leftMargin: Theme.space3; right: actions.left; rightMargin: Theme.space3; top: parent.top; bottom: parent.bottom } }

        Row {
            id: actions
            anchors { right: parent.right; rightMargin: Theme.space2 + 2; verticalCenter: parent.verticalCenter }
            spacing: Theme.space1

            IslandButton {
                anchors.verticalCenter: parent.verticalCenter
                onClicked: Overlays.open("ribbit-panel")
                Icon { name: "expand" }
            }
            MicButton { anchors.verticalCenter: parent.verticalCenter }
            // Enviar: círculo con el gradiente firma
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: 20
                opacity: input.text.trim() ? 1 : 0.45
                scale: sendTap.pressed ? 0.92 : sendHover.hovered ? 1.06 : 1
                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                Icon { anchors.centerIn: parent; themeName: "go-up-symbolic"; size: 18; color: "white" }
                HoverHandler { id: sendHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: sendTap; onTapped: win.submit() }
            }
        }
    }

    onVisibleChanged: if (!visible) { Ribbit.typing = false; if (Overlays.active !== "ribbit-panel") Voice.cancel() }
}
