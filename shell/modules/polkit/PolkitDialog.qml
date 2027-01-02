import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import "../../theme"
import "../../components"
import "../../services"

// Autenticación requerida (Figma Frame 22): el shell es el agente de Polkit.
// La foto de la cuenta con un candado, para qué se pide, campo de contraseña con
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
    property bool busy: false            // comprobando la contraseña
    property bool caps: false
    readonly property string who: flow?.selectedIdentity?.displayName ?? (Quickshell.env("USER") || "root")
    readonly property bool isMe: who === Quickshell.env("USER") || (flow?.selectedIdentity?.string ?? "").endsWith(":" + Quickshell.env("USER"))
    // para qué se pide, en palabras simples. Una orden se muestra siempre con su ruta: es lo que se va a permitir
    function reason(m) {
        const run = m.match(/^Authentication is needed to run [`'"](.+)['"] as (?:the super user|user (.+))$/)
        if (run) return "Un programa solicita abrir este elemento como " + (run[2] || "administrador") + ":"
        const es = m.match(/^Se (?:requiere|necesita) (?:autenticación|autenticarse|tu contraseña) para (?:para )?(.+)$/i)
        if (es) return "Para " + es[1]
        return m || "Una aplicación solicita realizar cambios en el equipo"
    }
    readonly property string order: ((flow?.message ?? "").match(/^Authentication is needed to run [`'"](.+)['"] as /) ?? ["", ""])[1]
    function checkCaps() { capsLater.restart() }
    onShownChanged: if (shown) checkCaps()
    Timer { id: capsLater; interval: 80; onTriggered: capsProc.running = true }
    Process {
        id: capsProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { win.caps = (JSON.parse(text).keyboards || []).some(k => k.main && k.capsLock) } catch (e) { /* solo falta el aviso */ } } }
    }
    property bool wrong: false           // la última clave no era: PAM no siempre lo dice y el campo solo se vaciaba

    Connections {
        target: agent
        function onAuthenticationRequestStarted() { win.reveal = false; win.wrong = false; win.busy = false; pass.text = ""; win.checkCaps() }
    }
    Connections {
        target: win.flow
        ignoreUnknownSignals: true
        function onAuthenticationSucceeded() { if (Overlays.active === "polkit") Overlays.close() }
        function onAuthenticationRequestCancelled() { if (Overlays.active === "polkit") Overlays.close() }
        function onAuthenticationFailed() { pass.text = ""; win.busy = false; win.wrong = true; shake.restart() }
        function onIsResponseRequiredChanged() { if (win.flow && win.flow.isResponseRequired) { win.busy = false; pass.forceActiveFocus() } }
    }

    function submit() { if (flow && pass.text !== "" && !busy) { busy = true; wrong = false; flow.submit(pass.text) } }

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
        property real s: win.shown ? 1 : 0.98
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on s { NumberAnimation { duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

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

            // de quién es la contraseña: su foto (o el símbolo de AnuraOS) con un candado
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 76; height: 76
                UserFace { visible: win.isMe; size: 76 }
                Rectangle {
                    visible: !win.isMe
                    anchors.fill: parent; radius: width / 2; color: Theme.accentSolid
                    Icon { anchors.centerIn: parent; themeName: "avatar-default-symbolic"; size: 34; tinted: true; color: "white" }
                }
                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: -4 }
                    width: 30; height: 30; radius: 15
                    color: Theme.accentSolid; border.width: 3; border.color: Theme.surfaceHighest
                    Icon { anchors.centerIn: parent; themeName: "system-lock-screen-symbolic"; size: 13; tinted: true; color: "white" }
                }
            }
            Column {
                width: parent.width
                spacing: 4
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: win.isMe ? "Escribe tu contraseña" : "Escribe la contraseña de " + win.who; font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap; maximumLineCount: 4
                    text: win.reason(win.flow?.message ?? "")
                    color: Theme.textSecondary
                }
                // la ruta aparte y entera: es lo que se va a permitir
                Rectangle {
                    visible: win.order !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, ord.implicitWidth + Theme.space4 * 2); height: ord.height + Theme.space2 * 2
                    radius: Theme.radiusXs + 2; color: Qt.alpha(Theme.textPrimary, 0.07)
                    Txt { id: ord; anchors.centerIn: parent; width: Math.min(implicitWidth, col.width - Theme.space4 * 2); horizontalAlignment: Text.AlignHCenter
                          wrapMode: Text.WrapAnywhere; maximumLineCount: 4; text: win.order; font.family: Theme.fontMono; font.pixelSize: Theme.labelSize + 1 }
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
                    readOnly: win.busy; opacity: win.busy ? 0.5 : 1
                    Keys.onPressed: e => { if (e.key === Qt.Key_CapsLock) win.checkCaps(); e.accepted = false }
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
                    visible: !win.busy
                    onClicked: win.reveal = !win.reveal
                    Icon { themeName: win.reveal ? "view-conceal-symbolic" : "view-reveal-symbolic"; size: 14; color: Theme.textSecondary }
                }
                Spinner { visible: win.busy; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } size: 18 }
            }
            Txt {
                width: parent.width
                // siempre ocupa su línea: al fallar, el cuadro crecía y los botones se corrían bajo el puntero
                horizontalAlignment: Text.AlignHCenter
                readonly property string note: Overlays.authNote(win.flow?.supplementaryMessage ?? "")
                text: win.busy ? "Comprobando…" : note || (win.wrong ? "Contraseña incorrecta. Inténtalo de nuevo." : win.caps ? "Bloq Mayús está activado" : win.isMe ? "Usa la contraseña de inicio de sesión" : "Solicítala al administrador del equipo")
                color: win.busy ? Theme.textSecondary : win.wrong || win.flow?.supplementaryIsError ? Theme.errorInk : win.caps ? Theme.warningInk : Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }

            Row {
                width: parent.width
                spacing: Theme.space3
                readonly property real half: (width - spacing) / 2
                GlassButton { width: parent.half; height: 46; text: "Cancelar"; onClicked: Overlays.close() }
                GlassButton { width: parent.half; height: 46; primary: true; text: win.busy ? "Comprobando…" : "Permitir"; enabled: pass.text !== "" && !win.busy; opacity: enabled ? 1 : 0.5; onClicked: win.submit() }
            }
        }
    }
} }
}
