import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Bóveda: una carpeta cifrada con gocryptfs (~/Bóveda). Cerrada, sus archivos son ilegibles en el disco;
// se abre con su contraseña y se cierra sola al bloquear la pantalla o cerrar sesión.
// Los archivos cifrados viven en ~/.local/share/anura/boveda. La contraseña pasa por stdin, nunca
// por la línea de comandos.
OverlayWindow {
    id: win
    name: "boveda"
    fullScreen: true

    readonly property string home: Quickshell.env("HOME")
    readonly property string cipher: home + "/.local/share/anura/boveda"
    readonly property string mnt: home + "/Bóveda"
    // "" mientras revisa · nueva · cerrada · abierta
    property string state: ""
    property string err: ""
    property bool reveal: false
    property bool busy: false

    function probe() { state = ""; err = ""; probeProc.running = true }
    onOpenChanged: if (open) { f1.text = ""; f2.text = ""; reveal = false; probe() }

    Process {
        id: probeProc
        command: ["sh", "-c", 'command -v gocryptfs >/dev/null || { echo falta; exit; }; mountpoint -q "$2" && echo abierta || { test -f "$1/gocryptfs.conf" && echo cerrada || echo nueva; }', "sh", win.cipher, win.mnt]
        stdout: StdioCollector {
            onStreamFinished: {
                win.state = text.trim()
                if (win.state === "nueva" || win.state === "cerrada") f1.input.forceActiveFocus()
            }
        }
    }
    // crear y abrir leen la contraseña de la primera línea de stdin
    Process {
        id: openProc
        stdinEnabled: true
        property bool create: false
        command: ["sh", "-c", 'IFS= read -r p; mkdir -p "$1" "$2" || exit 3; [ -z "$(ls -A "$2")" ] || exit 5; '
            + 'if [ "$3" = 1 ]; then printf "%s" "$p" | gocryptfs -init -q -passfile /dev/stdin "$1" >/dev/null || exit 4; fi; '
            + 'printf "%s" "$p" | gocryptfs -q -passfile /dev/stdin "$1" "$2"',
            "sh", win.cipher, win.mnt, create ? "1" : "0"]
        stderr: StdioCollector { id: openErr }
        onExited: code => {
            win.busy = false
            f1.text = ""; f2.text = ""
            if (code === 0) {
                Notifs.toast(create ? "Bóveda creada" : "Bóveda abierta", "Lo que guardes en Bóveda queda cifrado al cerrarla", "folder-locked-symbolic")
                Quickshell.execDetached(["xdg-open", win.mnt])
                Overlays.close()
            } else {
                // gocryptfs sale con 12 si la contraseña no es la correcta
                win.err = code === 12 ? "Contraseña incorrecta" : code === 5 ? "La carpeta Bóveda tiene archivos sin cifrar: muévelos a otra parte y vuelve a abrirla" : create ? "No se pudo crear la bóveda" : "No se pudo abrir la bóveda"
                shake.restart()
                f1.input.forceActiveFocus()
            }
        }
    }
    Process {
        id: closeProc
        command: ["sh", "-c", "exec anura-boveda cerrar 2>&1"]
        stdout: StdioCollector { id: closeOut }
        onExited: code => {
            win.busy = false
            if (code === 0) { Notifs.toast("Bóveda cerrada", "Sus archivos quedaron cifrados", "folder-locked-symbolic"); Overlays.close() }
            else win.err = /busy|ocupado/i.test(closeOut.text) ? "Algo tiene abierto un archivo de la bóveda: ciérralo y vuelve a intentar" : "No se pudo cerrar la bóveda"
        }
    }

    function submit() {
        if (busy) return
        if (state === "nueva") {
            if (f1.text.length < 8) { err = "Usa al menos 8 caracteres"; shake.restart(); return }
            if (f1.text !== f2.text) { err = "Las contraseñas no coinciden"; shake.restart(); f2.input.forceActiveFocus(); return }
        } else if (f1.text === "") return
        err = ""; busy = true
        openProc.create = state === "nueva"
        openProc.running = true
        openProc.write(f1.text + "\n")
    }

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
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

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

            // candado: se abre (gira y se aclara) cuando la bóveda está abierta
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 72; height: 72; radius: 20
                color: win.state === "abierta" ? Qt.alpha(Theme.success, 0.9) : Theme.accentPurple
                Behavior on color { ColorAnimation { duration: Motion.ambient } }
                Icon {
                    anchors.centerIn: parent; size: 30; color: "white"
                    themeName: win.state === "abierta" ? "folder-open-symbolic" : "system-lock-screen-symbolic"
                }
            }
            Column {
                width: parent.width
                spacing: 4
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold
                    text: ({ nueva: "Crear tu bóveda", cerrada: "Abrir la bóveda", abierta: "La bóveda está abierta", falta: "Falta gocryptfs" })[win.state] ?? "Bóveda"
                }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 4
                    color: Theme.textSecondary
                    text: ({ nueva: "Una carpeta cifrada para lo privado. Cerrada, nadie puede leerla, ni desde otro sistema.",
                             cerrada: "Escribe su contraseña para ver tus archivos.",
                             abierta: "Está en la carpeta Bóveda. Se cierra sola al bloquear la pantalla.",
                             falta: "Instálalo desde Anura Store o con: sudo pacman -S gocryptfs" })[win.state] ?? ""
                }
            }

            // contraseña (y su repetición al crear)
            PassField { id: f1; visible: win.state === "nueva" || win.state === "cerrada"; eye: true
                        hint: win.state === "nueva" ? "Contraseña nueva" : "Contraseña"
                        onAccepted: win.state === "nueva" ? f2.input.forceActiveFocus() : win.submit() }
            PassField { id: f2; visible: win.state === "nueva"; hint: "Repítela"; onAccepted: win.submit() }
            Txt {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap; maximumLineCount: 3
                text: win.err !== "" ? win.err : win.state === "nueva" ? "Si la olvidas no hay forma de recuperar lo que guardes: anótala en un lugar seguro." : ""
                color: win.err !== "" ? Theme.error : Theme.warning
                font.pixelSize: Theme.labelSize + 1
            }

            Row {
                width: parent.width
                spacing: Theme.space3
                visible: win.state !== ""
                readonly property real half: (width - spacing) / 2
                GlassButton {
                    width: parent.half; height: 46
                    text: win.state === "abierta" ? "Ver archivos" : "Cancelar"
                    onClicked: {
                        if (win.state === "abierta") { Quickshell.execDetached(["xdg-open", win.mnt]); Overlays.close() }
                        else Overlays.close()
                    }
                }
                GlassButton {
                    width: parent.half; height: 46; accent: true
                    visible: win.state !== "falta"
                    text: win.busy ? (win.state === "abierta" ? "Cerrando…" : "Abriendo…")
                        : ({ nueva: "Crear y abrir", cerrada: "Abrir", abierta: "Cerrar bóveda" })[win.state] ?? ""
                    onClicked: {
                        if (win.state === "abierta") { if (!win.busy) { win.err = ""; win.busy = true; closeProc.running = true } }
                        else win.submit()
                    }
                }
            }
        }
    }

    component PassField: Rectangle {
        id: pf
        property alias input: ti
        property alias text: ti.text
        property string hint
        property bool eye: false
        signal accepted()
        width: parent.width
        height: 48
        radius: Theme.radiusMd
        color: Qt.alpha(Theme.accentPurple, 0.1)
        border.width: 1.5
        border.color: win.err !== "" ? Theme.error : Qt.alpha(Theme.accentPurple, ti.activeFocus ? 0.85 : 0.45)
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }
        Icon { id: lk; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; themeName: "system-lock-screen-symbolic"; size: 14; color: Theme.textSecondary }
        TextInput {
            id: ti
            anchors { left: lk.right; leftMargin: Theme.space3; right: parent.right; rightMargin: pf.eye ? 40 : Theme.space3; verticalCenter: parent.verticalCenter }
            echoMode: win.reveal ? TextInput.Normal : TextInput.Password
            passwordCharacter: "•"
            color: Theme.textPrimary
            font.family: Theme.fontUi
            font.pixelSize: Theme.bodySize + 2
            font.letterSpacing: win.reveal ? 0 : 2
            clip: true
            activeFocusOnTab: true; Accessible.name: pf.hint; Accessible.passwordEdit: true
            onTextChanged: if (text !== "") win.err = ""
            onAccepted: pf.accepted()
            Txt { anchors.fill: parent; visible: ti.text === ""; text: pf.hint; color: Theme.textSecondary; font.letterSpacing: 0 }
        }
        IslandButton {
            visible: pf.eye
            anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
            label: win.reveal ? "Ocultar la contraseña" : "Mostrar la contraseña"
            onClicked: win.reveal = !win.reveal
            Icon { themeName: win.reveal ? "view-conceal-symbolic" : "view-reveal-symbolic"; size: 14; color: Theme.textSecondary }
        }
    }
}
