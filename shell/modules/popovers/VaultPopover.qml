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
    property string held: ""        // «3 elementos · 12 MB», con la bóveda abierta
    readonly property bool ready: state === "nueva" ? f1.text.length >= 8 && f1.text === f2.text : state === "cerrada" ? f1.text !== "" : true
    // 0-4: el largo pesa más que los símbolos (una frase larga es mejor que «P4ss!»)
    readonly property int strength: {
        const t = f1.text, kinds = [/[a-zñáéíóú]/, /[A-ZÑÁÉÍÓÚ]/, /\d/, /[^\wñáéíóúÑÁÉÍÓÚ]/].filter(r => r.test(t)).length
        if (!t) return 0
        if (t.length < 8 || new Set(t).size < 5 || /^\d+$/.test(t)) return 1
        return Math.min(4, 1 + (t.length >= 10 ? 1 : 0) + (t.length >= 14 ? 1 : 0) + (kinds >= 3 || t.length >= 18 ? 1 : 0))
    }

    property var recent: []         // lo último guardado: [{ path, dir }]
    property bool caps: false
    function checkCaps() { capsLater.restart() }
    Timer { id: capsLater; interval: 80; onTriggered: capsProc.running = true }
    Process {
        id: capsProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { win.caps = (JSON.parse(text).keyboards || []).some(k => k.main && k.capsLock) } catch (e) { /* solo falta el aviso */ } } }
    }
    Process {
        id: recentProc
        command: ["sh", "-c", 'find "$1" -mindepth 1 -maxdepth 1 ! -name ".*" -printf "%T@\\t%y\\t%f\\n" 2>/dev/null | sort -rn | head -4', "sh", win.mnt]
        stdout: StdioCollector { onStreamFinished: win.recent = text.split("\n").filter(l => l).map(l => { const f = l.split("\t"); return { path: win.mnt + "/" + f.slice(2).join("\t"), name: f.slice(2).join("\t"), dir: f[1] === "d" } }) }
    }
    // qué programa no deja cerrarla
    Process {
        id: whoProc
        command: ["sh", "-c", 'find /proc/[0-9]*/cwd /proc/[0-9]*/fd -maxdepth 1 \\( -lname "$1" -o -lname "$1/*" \\) 2>/dev/null | cut -d/ -f3 | sort -u | while read -r p; do cat "/proc/$p/comm"; done | sort -u | head -3', "sh", win.mnt]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").filter(x => x).map(x => AppProc.title(DesktopEntries.heuristicLookup(x), x))
            if (l.length) win.err = "Hay archivos de la bóveda abiertos en " + l.join(", ") + ". Ciérralo e inténtalo de nuevo"
        } }
    }

    function probe() { state = ""; err = ""; recent = []; checkCaps(); probeProc.running = true }
    onOpenChanged: if (open) { f1.text = ""; f2.text = ""; reveal = false; probe() }

    Process {
        id: probeProc
        command: ["sh", "-c", 'command -v gocryptfs >/dev/null || { echo falta; exit; }; mountpoint -q "$2" && echo abierta || { test -f "$1/gocryptfs.conf" && echo cerrada || echo nueva; }; mountpoint -q "$2" && { find "$2" -mindepth 1 -maxdepth 1 | wc -l; du -sb "$2" 2>/dev/null | cut -f1; }', "sh", win.cipher, win.mnt]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n"), n = +l[1] || 0, b = +l[2] || 0
                win.held = n === 0 ? "Vacía" : (n === 1 ? "1 elemento" : n + " elementos") + " · " + (b >= 1e9 ? (b / 1e9).toFixed(1).replace(".", ",") + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " kB")
                win.state = l[0]
                if (win.state === "abierta") recentProc.running = true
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
                Notifs.toast(create ? "Bóveda creada" : "Bóveda abierta", "El contenido de Bóveda se cifra al cerrarla", "folder-locked-symbolic")
                Quickshell.execDetached(["xdg-open", win.mnt])
                Overlays.close()
            } else {
                // gocryptfs sale con 12 si la contraseña no es la correcta
                win.err = code === 12 ? "Contraseña incorrecta" : code === 5 ? "La carpeta Bóveda contiene archivos sin cifrar. Muévelos a otra ubicación y vuelve a abrirla" : create ? "No se pudo crear la bóveda" : "No se pudo abrir la bóveda"
                shake.restart()
                // se creó pero no se pudo abrir: reintentar volvía a crearla y fallaba siempre
                if (create && code !== 3 && code !== 4 && code !== 5) win.state = "cerrada"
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
            if (code === 0) { Notifs.toast("Bóveda cerrada", "Los archivos están cifrados", "folder-locked-symbolic"); Overlays.close() }
            else {
                const held = /busy|ocupado/i.test(closeOut.text)
                win.err = held ? "Una app está usando un archivo de la bóveda. Ciérrala e inténtalo de nuevo" : "No se pudo cerrar la bóveda"
                if (held) whoProc.running = true
            }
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
        borderColor: Theme.panelBorder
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

            // candado dibujado: el arco se levanta y gira al abrirse
            Rectangle {
                id: lock
                readonly property bool isOpen: win.state === "abierta"
                anchors.horizontalCenter: parent.horizontalCenter
                width: 84; height: 84; radius: 26
                color: isOpen ? Theme.success : Theme.accentSolid
                Behavior on color { ColorAnimation { duration: Motion.ambient } }
                Item {
                    anchors.centerIn: parent; anchors.verticalCenterOffset: 1
                    width: 36; height: 44
                    Item {
                        x: 7; width: 22; clip: true; height: 24
                        y: lock.isOpen ? -5 : 1
                        transformOrigin: Item.BottomRight; rotation: lock.isOpen ? 22 : 0
                        Behavior on y { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutBack } }
                        Behavior on rotation { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutBack } }
                        Rectangle { width: 22; height: 40; radius: 11; color: "transparent"; border.width: 4.5; border.color: "white" }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom; width: 36; height: 25; radius: 8; color: "white"
                        Rectangle { anchors.centerIn: parent; width: 5; height: 10; radius: 2.5; color: lock.color }
                    }
                }
                // mientras comprueba la contraseña late una vez y otra
                SequentialAnimation on scale { running: win.busy && !Prefs.calm; loops: Animation.Infinite; alwaysRunToEnd: true
                    NumberAnimation { to: 0.94; duration: Motion.ambient; easing.type: Easing.InOutQuad } NumberAnimation { to: 1; duration: Motion.ambient; easing.type: Easing.InOutQuad } }
            }
            Column {
                width: parent.width
                spacing: 4
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold
                    text: ({ nueva: "Crear una bóveda", cerrada: "Abrir la bóveda", abierta: "La bóveda está abierta", falta: "Componente requerido" })[win.state] ?? "Bóveda"
                }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 4
                    color: Theme.textSecondary
                    text: ({ nueva: "Carpeta cifrada para archivos privados. Mientras está cerrada, nadie puede acceder a su contenido.",
                             cerrada: "Escribe la contraseña para acceder a tus archivos.",
                             abierta: win.held + ". Se cierra al bloquear la pantalla.",
                             falta: "La bóveda requiere gocryptfs para cifrar los archivos. Instálalo desde la Tienda y vuelve a abrirla." })[win.state] ?? ""
                }
            }

            // lo último que guardaste: se abre desde aquí
            Column {
                visible: win.state === "abierta" && win.recent.length > 0
                width: parent.width; spacing: 2
                Repeater {
                    model: win.recent
                    Rectangle {
                        id: rf
                        required property var modelData
                        width: parent.width; height: 40; radius: Theme.radiusSm; color: rfArea.containsMouse ? Theme.hoverTint : "transparent"
                        function go() { Quickshell.execDetached(["xdg-open", modelData.path]); Overlays.close() }
                        Icon { id: rfIc; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 18; themeName: rf.modelData.dir ? "folder" : /\.(png|jpe?g|webp|gif)$/i.test(rf.modelData.name) ? "image-x-generic" : /\.pdf$/i.test(rf.modelData.name) ? "application-pdf" : "text-x-generic" }
                        Txt { anchors { left: rfIc.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } text: rf.modelData.name; elide: Text.ElideMiddle }
                        MouseArea { id: rfArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rf.go() }
                        KeyArea { gap: 0; radius: rf.radius; name: "Abrir " + rf.modelData.name; onActivated: rf.go() }
                    }
                }
            }

            // contraseña (y su repetición al crear)
            PassField { id: f1; visible: win.state === "nueva" || win.state === "cerrada"; eye: true
                        hint: win.state === "nueva" ? "Contraseña nueva" : "Contraseña"
                        onAccepted: win.state === "nueva" ? f2.input.forceActiveFocus() : win.submit() }
            PassField { id: f2; visible: win.state === "nueva"; hint: "Confirmar contraseña"; onAccepted: win.submit() }
            // qué tan difícil es de adivinar, mientras se escribe
            Row {
                visible: win.state === "nueva" && f1.text !== ""
                id: meter
                width: parent.width; spacing: Theme.space1
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: (meter.width - 124) / 4 - meter.spacing; height: 5; radius: 2.5; anchors.verticalCenter: parent.verticalCenter
                        color: index < win.strength ? (win.strength < 2 ? Theme.error : win.strength < 3 ? Theme.warning : Theme.success) : Theme.hoverTint
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                    }
                }
                Txt { leftPadding: Theme.space2; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                      text: f1.text.length < 8 ? "Faltan " + (8 - f1.text.length) : f2.text !== "" && f1.text !== f2.text ? "No coinciden" : ["", "Contraseña débil", "Aceptable", "Buena", "Muy buena"][win.strength] }
            }
            Txt {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap; maximumLineCount: 3
                text: win.err !== "" ? win.err : win.caps && (win.state === "nueva" || win.state === "cerrada") ? "Bloq Mayús está activado" : ""
                color: win.err !== "" ? Theme.errorInk : Theme.warningInk
                font.pixelSize: Theme.labelSize + 1
            }

            // al crearla: lo único que no tiene arreglo, imposible de pasar por alto
            Rectangle {
                visible: win.state === "nueva"
                width: parent.width; height: warnT.implicitHeight + Theme.space3 * 2; radius: Theme.radiusSm; color: Qt.alpha(Theme.warning, 0.13)
                Icon { id: warnI; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 18; tinted: true; color: Theme.warningInk; themeName: "dialog-warning-symbolic" }
                Txt { id: warnT; anchors { left: warnI.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                      wrapMode: Text.WordWrap; maximumLineCount: 3; font.pixelSize: Theme.labelSize + 1
                      text: "Si olvidas la contraseña, no podrás recuperar el contenido. Guárdala en un lugar seguro." }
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
                    width: parent.half; height: 46; primary: true
                    opacity: win.ready || win.busy ? 1 : 0.5
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    text: win.busy ? (win.state === "abierta" ? "Cerrando…" : "Abriendo…")
                        : ({ nueva: "Crear y abrir", cerrada: "Abrir", abierta: "Cerrar bóveda", falta: "Ir a la Tienda" })[win.state] ?? ""
                    onClicked: {
                        if (win.state === "falta") Overlays.app("store", "gocryptfs")
                        else if (win.state === "abierta") { if (!win.busy) { win.err = ""; win.busy = true; closeProc.running = true } }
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
            Keys.onPressed: e => { if (e.key === Qt.Key_CapsLock) win.checkCaps(); e.accepted = false }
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
