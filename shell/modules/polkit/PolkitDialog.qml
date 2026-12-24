import QtQuick
import Quickshell
import Quickshell.Services.Polkit
import "../../theme"
import "../../components"
import "../../services"

// Autenticación requerida (Figma Frame 22): el shell es el agente de Polkit.
// Candado con gradiente, mensaje de la app, la cuenta, campo de contraseña con
// ojo para mostrarla, Cancelar y Autenticar. Si la contraseña falla, avisa y
// deja reintentar. El agente vive siempre; el cuadro se crea al pedir la contraseña y se suelta después.
Scope {
    id: root
    PolkitAgent {
        id: agent
        onAuthenticationRequestStarted: Overlays.open("polkit")
    }
    readonly property bool open: Overlays.active === "polkit"
    // Esc / clic fuera (o abrir otra cosa encima) también cancelan la solicitud
    onOpenChanged: if (!open && agent.flow && !agent.flow.isCompleted) agent.flow.cancelAuthenticationRequest()

    LazyOverlay { name: "polkit"; OverlayWindow {
    id: win
    name: "polkit"
    fullScreen: true

    readonly property var flow: agent.flow
    // al aceptarse la clave el agente suelta la solicitud, a veces antes de avisar que salió bien: sin solicitud no
    // hay nada que pedir, y el cuadro se quedaba en pantalla con la contraseña escrita
    onFlowChanged: if (!flow) { pass.text = ""; if (Overlays.active === "polkit") Overlays.close() }
    property bool reveal: false
    property bool wrong: false           // la última clave no era: PAM no siempre lo dice y el campo solo se vaciaba

    Connections {
        target: agent
        function onAuthenticationRequestStarted() { win.reveal = false; win.wrong = false; pass.text = "" }
    }
    Connections {
        target: win.flow
        ignoreUnknownSignals: true
        function onAuthenticationSucceeded() { if (Overlays.active === "polkit") Overlays.close() }
        function onAuthenticationRequestCancelled() { if (Overlays.active === "polkit") Overlays.close() }
        function onAuthenticationFailed() { pass.text = ""; win.wrong = true; shake.restart() }
        function onIsResponseRequiredChanged() { if (win.flow && win.flow.isResponseRequired) pass.forceActiveFocus() }
    }

    function submit() { if (flow && pass.text !== "") { flow.submit(pass.text) } }

    Rectangle { anchors.fill: parent; color: Theme.modalVeil }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusXl
        width: 440
        height: col.implicitHeight + Theme.space6 * 2
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.94
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }

        transform: Translate { id: tr }
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: tr; property: "x"; to: -10; duration: Motion.shake }
            NumberAnimation { target: tr; property: "x"; to: 10; duration: Motion.nudge }
            NumberAnimation { target: tr; property: "x"; to: 0; duration: Motion.shake }
        }

        Column {
            id: col
            x: Theme.space6; y: Theme.space6
            width: card.width - Theme.space6 * 2
            spacing: Theme.space4

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 72; height: 72; radius: 20
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                Icon { anchors.centerIn: parent; themeName: "system-lock-screen-symbolic"; size: 30; color: "white" }
            }
            Column {
                width: parent.width
                spacing: 4
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Autenticación requerida"; font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 3
                    text: win.flow?.message || "Una aplicación necesita privilegios de administrador"
                    color: Theme.textSecondary
                }
            }

            // cuenta
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: who.implicitWidth + 30 + Theme.space4 * 2
                height: 40; radius: 20
                color: Theme.surfaceHigh
                border.width: 1; border.color: Theme.innerBorder
                Rectangle {
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: 14
                    color: Theme.accentPurple
                    AnuraLogo { anchors.centerIn: parent; size: 18; onAccent: true }
                }
                Txt {
                    id: who
                    x: 44; anchors.verticalCenter: parent.verticalCenter
                    width: implicitWidth
                    text: win.flow?.selectedIdentity?.displayName ?? (Quickshell.env("USER") || "root")
                    font.weight: Font.Medium
                }
            }

            // contraseña
            Rectangle {
                width: parent.width
                height: 48
                radius: Theme.radiusMd
                color: Qt.alpha(Theme.accentPurple, 0.1)
                border.width: 1.5
                border.color: win.wrong || win.flow?.supplementaryIsError ? Theme.error : Qt.alpha(Theme.accentPurple, pass.activeFocus ? 0.85 : 0.45)
                Icon { id: lk; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; themeName: "system-lock-screen-symbolic"; size: 14; color: Theme.textSecondary }
                TextInput {
                    id: pass
                    anchors { left: lk.right; leftMargin: Theme.space3; right: eye.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    echoMode: win.reveal ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: Theme.bodySize + 2
                    font.letterSpacing: win.reveal ? 0 : 2
                    clip: true
                    focus: win.open; activeFocusOnTab: true; Accessible.name: "Contraseña"; Accessible.passwordEdit: true
                    onAccepted: win.submit()
                    onTextEdited: win.wrong = false
                    Txt {
                        anchors.fill: parent
                        visible: pass.text === ""
                        // PAM pide «Password:» si la sesión no tiene locale en español (p. ej. el shell
                        // relanzado sin LANG): se muestra siempre en español
                        text: (win.flow?.inputPrompt || "Contraseña").replace(/:\s*$/, "").replace(/^password$/i, "Contraseña")
                        color: Theme.textSecondary
                    }
                }
                IslandButton {
                    id: eye
                    anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                    label: win.reveal ? "Ocultar la contraseña" : "Mostrar la contraseña"
                    onClicked: win.reveal = !win.reveal
                    Icon { themeName: win.reveal ? "view-conceal-symbolic" : "view-reveal-symbolic"; size: 14; color: Theme.textSecondary }
                }
            }
            Txt {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                text: Overlays.authNote(win.flow?.supplementaryMessage ?? "") || (win.wrong ? "Contraseña incorrecta. Inténtalo de nuevo." : "")
                color: win.wrong || win.flow?.supplementaryIsError ? Theme.error : Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }

            Row {
                width: parent.width
                spacing: Theme.space3
                readonly property real half: (width - spacing) / 2
                GlassButton { width: parent.half; height: 46; text: "Cancelar"; onClicked: Overlays.close() }
                GlassButton { width: parent.half; height: 46; accent: true; text: "Autenticar"; onClicked: win.submit() }
            }
        }
    }
} }
}
