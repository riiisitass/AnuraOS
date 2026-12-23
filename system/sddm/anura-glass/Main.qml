import QtQuick
import SddmComponents 2.0

// AnuraOS v2 · inicio de sesión (Tonal Translúcido: cápsulas tonales sin bordes duros) (Figma Frame 14): reloj y fecha, avatar con
// la rana, nombre, campo de contraseña en píldora con flecha, sesión y teclado
// abajo a la izquierda; suspender, reiniciar y apagar abajo a la derecha.
// Colores en theme.conf (los mismos tokens de shell/theme/Theme.qml).
Rectangle {
    id: root
    width: 1920; height: 1080
    color: "black"

    readonly property color accent: config.accent
    readonly property color accent2: config.accent2
    readonly property color glass: config.glass
    readonly property color border: config.border
    readonly property color text1: config.text
    readonly property color text2: config.text2
    readonly property string font: config.font || "Inter"
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool failed: false

    TextConstants { id: tc }
    Connections {
        target: sddm
        function onLoginFailed() { root.failed = true; pass.text = ""; shake.restart() }
        function onLoginSucceeded() { root.failed = false }
    }

    Image { anchors.fill: parent; source: config.background; fillMode: Image.PreserveAspectCrop; smooth: true }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.12) }
    // sale del mismo tono que el fondo de GRUB y Plymouth (#0B0B10) con un fundido: sin salto de color
    Rectangle {
        id: arranque
        anchors.fill: parent; z: 100; color: "#0B0B10"
        NumberAnimation on opacity { from: 1; to: 0; duration: 600; easing.type: Easing.OutCubic }
        visible: opacity > 0
    }

    component Glass: Rectangle {
        color: root.glass; border.width: border.color.a > 0 ? 1 : 0; border.color: root.border; radius: height / 2
    }
    component Label: Text { color: root.text1; font.family: root.font; renderType: Text.NativeRendering }
    component Glyph: Canvas {
        // íconos simples dibujados (sin depender de un tema de íconos en el greeter)
        property string kind
        width: 18; height: 18
        onPaint: {
            const c = getContext("2d"); c.reset(); c.strokeStyle = root.text1; c.fillStyle = root.text1; c.lineWidth = 1.6; c.lineCap = "round"
            const w = width, h = height
            if (kind === "power") { c.beginPath(); c.arc(w/2, h/2+1, 6.5, -Math.PI*0.3, Math.PI*1.3); c.stroke(); c.beginPath(); c.moveTo(w/2, 1.5); c.lineTo(w/2, h/2); c.stroke() }
            else if (kind === "reboot") { c.beginPath(); c.arc(w/2, h/2, 6.5, -Math.PI*0.2, Math.PI*1.6); c.stroke(); c.beginPath(); c.moveTo(w-2.5, 2.5); c.lineTo(w-2.5, 7); c.lineTo(w-7, 7); c.stroke() }
            else if (kind === "moon") { c.beginPath(); c.arc(w/2, h/2, 7, 0, Math.PI*2); c.fill(); c.globalCompositeOperation = "destination-out"; c.beginPath(); c.arc(w/2+4, h/2-3, 6, 0, Math.PI*2); c.fill() }
            else if (kind === "arrow") { c.strokeStyle = "white"; c.lineWidth = 2; c.beginPath(); c.moveTo(4, h/2); c.lineTo(w-4, h/2); c.moveTo(w/2+1, 4.5); c.lineTo(w-4, h/2); c.lineTo(w/2+1, h-4.5); c.stroke() }
            else if (kind === "lock") { c.fillRect(4, 8, w-8, h-10); c.beginPath(); c.arc(w/2, 8, 4, Math.PI, 0); c.stroke() }
            else if (kind === "screen") { c.strokeRect(2, 3.5, w-4, h-8); c.beginPath(); c.moveTo(2, 7); c.lineTo(w-2, 7); c.stroke() }
            else if (kind === "kbd") { c.strokeRect(1.5, 4.5, w-3, h-9); for (let i = 0; i < 4; i++) c.fillRect(4 + i*3.2, 7.5, 1.6, 1.6); c.fillRect(5, 11, w-10, 1.6) }
            else if (kind === "wifi") { for (let r of [7, 4.5]) { c.beginPath(); c.arc(w/2, h-3, r, Math.PI*1.25, Math.PI*1.75); c.stroke() } c.beginPath(); c.arc(w/2, h-3, 1.2, 0, Math.PI*2); c.fill() }
        }
    }

    // ── Reloj ──
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.19
        spacing: 4
        Label { id: clock; anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 150; font.weight: Font.Bold; text: Qt.formatTime(new Date(), "HH:mm") }
        Label {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 22; color: root.text2
            text: Qt.locale("es_CL").toString(new Date(), "dddd d 'de' MMMM")
        }
        Timer { interval: 1000; running: true; repeat: true; onTriggered: { clock.text = Qt.formatTime(new Date(), "HH:mm"); date.text = Qt.locale("es_CL").toString(new Date(), "dddd d 'de' MMMM") } }
    }

    // ── Usuario y contraseña ──
    Column {
        id: login
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.455
        spacing: 18
        transform: Translate { id: tr }
        SequentialAnimation {
            id: shake; loops: 2
            NumberAnimation { target: tr; property: "x"; to: -12; duration: 50 }
            NumberAnimation { target: tr; property: "x"; to: 12; duration: 80 }
            NumberAnimation { target: tr; property: "x"; to: 0; duration: 50 }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 160; height: 160; radius: 80
            color: root.accent
            Image {
                anchors.centerIn: parent
                width: 96; height: 96
                // el avatar genérico del sistema se cambia por el símbolo de AnuraOS
                readonly property string face: userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 4) || ""
                source: face && !/default|faces\/\.face\.icon$/.test(face) ? face : "rana.png"
                fillMode: Image.PreserveAspectFit
                onStatusChanged: if (status === Image.Error) source = "rana.png"
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.userIndex = (root.userIndex + 1) % Math.max(1, userModel.count) }
        }
        Label {
            id: who
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 26; font.weight: Font.DemiBold
            readonly property string login: userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 1) || ""
            readonly property string real: userModel.data(userModel.index(root.userIndex, 0), Qt.UserRole + 2) || ""
            text: real || (login.charAt(0).toUpperCase() + login.slice(1))
        }
        Glass {
            width: 500; height: 56
            border.color: root.failed ? "#EF4444" : pass.activeFocus ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.8) : root.border
            Glyph { kind: "lock"; x: 22; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14 }
            TextInput {
                id: pass
                anchors { left: parent.left; leftMargin: 50; right: go.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                echoMode: TextInput.Password; passwordCharacter: "•"
                color: root.text1; font.family: root.font; font.pixelSize: 20; font.letterSpacing: 3
                focus: true; clip: true
                Keys.onPressed: e => { if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { sddm.login(who.login, pass.text, root.sessionIndex); e.accepted = true } }
                Label { anchors.verticalCenter: parent.verticalCenter; visible: pass.text === ""; text: "Contraseña"; color: root.text2; font.pixelSize: 17; font.letterSpacing: 0 }
            }
            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 40; height: 40; radius: 20
                color: root.accent
                Glyph { kind: "arrow"; anchors.centerIn: parent }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sddm.login(who.login, pass.text, root.sessionIndex) }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: 14; color: root.failed ? "#EF4444" : root.text2
            text: root.failed ? "Contraseña incorrecta. Inténtalo de nuevo." : keyboard.capsLock ? "Bloq Mayús está activado" : "Pulsa Enter para iniciar sesión"
        }
    }

    // ── Estado arriba a la derecha ──
    Glass {
        anchors { top: parent.top; right: parent.right; margins: 56 }
        width: stRow.implicitWidth + 44; height: 56
        // batería: necesita GreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1 (lo pone anura-sddm.conf)
        property string battery: ""
        function readBattery() {
            for (const b of ["BAT0", "BAT1", "BAT"]) {
                const x = new XMLHttpRequest()
                x.open("GET", "file:///sys/class/power_supply/" + b + "/capacity", false)
                try { x.send(); if (x.responseText.trim()) { battery = x.responseText.trim(); return } } catch (e) {}
            }
        }
        Component.onCompleted: readBattery()
        Timer { interval: 60000; running: true; repeat: true; onTriggered: parent.readBattery() }
        Row {
            id: stRow
            anchors.centerIn: parent; spacing: 16
            Glyph { kind: "wifi"; anchors.verticalCenter: parent.verticalCenter }
            Rectangle {
                visible: parent.parent.battery !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: 24; height: 12; radius: 3; color: "transparent"; border.width: 1.5; border.color: root.text1
                Rectangle { x: 2.5; y: 2.5; height: parent.height - 5; radius: 1; color: root.text1; width: (parent.width - 5) * (parseInt(parent.parent.parent.battery) || 0) / 100 }
                Rectangle { x: parent.width + 1; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 5; radius: 1; color: root.text1 }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; text: parent.parent.battery !== "" ? parent.parent.battery + "%" : Qt.formatTime(new Date(), "HH:mm"); font.pixelSize: 15; font.weight: Font.DemiBold }
        }
    }

    // ── Sesión y teclado ──
    Glass {
        id: sessBox
        anchors { left: parent.left; bottom: parent.bottom; margins: 56 }
        width: sessRow.implicitWidth + 48; height: 64
        Row {
            id: sessRow
            anchors.centerIn: parent; spacing: 14
            Glyph { kind: "screen"; anchors.verticalCenter: parent.verticalCenter }
            Label {
                anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; font.weight: Font.Medium
                text: (sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) || "AnuraOS (Hyprland)").replace(/^Hyprland.*$/, "AnuraOS (Hyprland)")
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, sessionModel.count) }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; text: "⌄"; color: root.text2; font.pixelSize: 16 }
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 26; color: root.border }
            Glyph { kind: "kbd"; anchors.verticalCenter: parent.verticalCenter }
            Label {
                anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 16; font.weight: Font.Medium
                // en Wayland sddm no informa la distribución: se lee la del sistema (la misma que usa cage)
                property string sistema: "latam"
                Component.onCompleted: {
                    const x = new XMLHttpRequest()
                    x.open("GET", "file:///etc/X11/xorg.conf.d/00-keyboard.conf", false)
                    try { x.send(); const m = /"XkbLayout"\s+"([^"]+)"/.exec(x.responseText); if (m) sistema = m[1] } catch (e) {}
                }
                text: (keyboard.layouts[keyboard.currentLayout]?.shortName || sistema).toUpperCase()
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % Math.max(1, keyboard.layouts.length) }
            }
        }
    }

    // ── Energía ──
    Glass {
        anchors { right: parent.right; bottom: parent.bottom; margins: 56 }
        width: 220; height: 64
        Row {
            anchors.centerIn: parent; spacing: 20
            Repeater {
                model: [["moon", sddm.canSuspend, () => sddm.suspend()], ["reboot", sddm.canReboot, () => sddm.reboot()], ["power", sddm.canPowerOff, () => sddm.powerOff()]]
                Rectangle {
                    required property var modelData
                    width: 46; height: 46; radius: 23
                    color: ma.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                    opacity: modelData[1] ? 1 : 0.4
                    Glyph { kind: modelData[0]; anchors.centerIn: parent }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: modelData[1]; cursorShape: Qt.PointingHandCursor; onClicked: modelData[2]() }
                }
            }
        }
    }

    Component.onCompleted: pass.forceActiveFocus()
}
