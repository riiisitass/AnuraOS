import QtQuick
import SddmComponents 2.0

// AnuraOS v2 · inicio de sesión. Misma composición que el bloqueo (shell/modules/lock/LockView.qml): fecha y hora
// arriba al centro, y abajo, en el mismo eje, quién eres y la contraseña. Las tres cápsulas de abajo comparten línea.
// De día usa el bosque de día y cápsulas claras; de noche, el de noche y cápsulas oscuras.
// Se dibuja sin aceleración (cage con pixman): nada de MultiEffect ni desenfoques. La sombra del texto suelto son
// dos copias corridas, y no queda ninguna animación andando.
Rectangle {
    id: root
    width: 1920; height: 1080
    color: "#0B0B10"

    property date now: new Date()
    // reloj de 12 horas, si así está en Personalizar: lo deja escrito el escritorio (shell/services/Clock.qml)
    readonly property bool h12: {
        const x = new XMLHttpRequest()
        x.open("GET", "file:///var/lib/anura/reloj12", false)
        try { x.send(); return x.responseText.trim() === "1" } catch (e) { return false }
    }
    readonly property string hour: h12 ? (now.getHours() % 12 || 12) + Qt.formatTime(now, ":mm") : Qt.formatTime(now, "HH:mm")
    readonly property bool day: now.getHours() >= 7 && now.getHours() < 20
    readonly property color accent: day ? (config.accentDay || "#326FD0") : (config.accent || "#3B82F6")
    // los mismos tonos que Theme.qml
    readonly property color glass: day ? Qt.rgba(244/255, 248/255, 254/255, 0.72) : Qt.rgba(18/255, 24/255, 35/255, 0.62)
    readonly property color glassEdge: day ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.12)
    readonly property color text1: day ? "#11151E" : "#F3F6FC"
    readonly property color text2: day ? "#4A566B" : "#9BA8BE"
    readonly property color hover: day ? Qt.rgba(17/255, 21/255, 30/255, 0.08) : Qt.rgba(1, 1, 1, 0.14)
    readonly property string font: config.font || "Inter"
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool failed: false
    property string locked: ""          // aviso de cuenta cerrada por varios intentos
    property bool checking: false
    readonly property string userLogin: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 1) || ""
    readonly property string userReal: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 2) || ""
    readonly property string userFace: userModel.data(userModel.index(userIndex, 0), Qt.UserRole + 4) || ""

    // en reposo, como el bloqueo: solo el paisaje y la hora grande detrás de las montañas. Mover el mouse o escribir
    // trae la foto y la contraseña; la primera letra no se pierde, porque el campo siempre tiene el teclado
    property bool awake: false
    function wake() { awake = true; doze.restart() }
    Timer { id: doze; interval: 25000; onTriggered: if (pass.text === "" && !root.checking) root.awake = false; else restart() }

    function enter() {
        if (checking) return
        checking = true; locked = ""; stuck.restart()
        sddm.login(userLogin, pass.text, sessionIndex)
    }
    // sin respuesta en medio minuto se puede volver a intentar, en vez de quedar en «Iniciando sesión…»
    Timer { id: stuck; interval: 30000; onTriggered: root.checking = false }
    // escribir con un botón enfocado sigue en la contraseña: si no, el Enter del final apagaba el equipo
    function typeBack(e) {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier) || !/^[\x21-\uffff]$/.test(e.text)) return
        wake(); pass.forceActiveFocus(); pass.insert(pass.length, e.text); failed = false; e.accepted = true
    }
    Connections {
        target: sddm
        // tras varios errores la cuenta queda cerrada unos minutos y ni la contraseña correcta entra: hay que decirlo
        function onInformationMessage(message) {
            if (!/lock|bloquead/i.test(message)) return
            const min = message.match(/(\d+)\s*min/i)
            root.locked = "Demasiados intentos. Vuelve a intentarlo en " + (min && +min[1] === 1 ? "1 minuto" : (min ? min[1] : "10") + " minutos")
        }
        function onLoginFailed() { root.checking = false; root.failed = true; pass.text = ""; shake.restart(); pass.forceActiveFocus() }
        function onLoginSucceeded() { root.failed = false }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    Image {
        anchors.fill: parent
        source: root.day ? (config.backgroundDay || config.background) : config.background
        sourceSize.width: Math.min(2560, root.width)
        fillMode: Image.PreserveAspectCrop; smooth: true
        onStatusChanged: if (status === Image.Error && source != config.background) source = config.background
    }
    // la hora de reposo y, delante, las montañas de la misma foto (shell/assets/crestas, scripts/crestas.py)
    Item {
        id: rest
        anchors.fill: parent
        visible: opacity > 0
        opacity: root.awake ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        readonly property real k: Math.max(0.7, Math.min(3, height / 1080))
        // las cumbres, en esta pantalla: la foto es 16:9 y la llena recortándose
        readonly property real ridge: 0.5 + (0.462 - 0.5) * Math.max(1, width * 9 / 16 / Math.max(1, height))
        Loose {
            id: restHour
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((rest.ridge + 0.012) * rest.height - ascent)
            size: Math.round(320 * rest.k); weight: Font.Bold; alpha: 1
            text: root.hour
        }
        Image {
            anchors.fill: parent
            source: "cumbres-" + (root.day ? "dia" : "noche") + ".webp"
            sourceSize.width: Math.min(2560, root.width)
            fillMode: Image.PreserveAspectCrop; smooth: true
        }
        Loose {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(restHour.y + restHour.ascent - restHour.size * 0.73 - 34 * rest.k - height)
            size: Math.round(26 * rest.k); weight: Font.DemiBold
            text: date.text
        }
        Loose {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(60 * ui.scale) }
            size: Math.round(14 * ui.scale); alpha: 0.85
            text: "Presiona una tecla para iniciar sesión"
        }
    }
    HoverHandler {
        // el primer punto es donde ya estaba el puntero: despierta solo si de verdad se movió
        property point first: Qt.point(-1, -1)
        onPointChanged: {
            const at = point.position
            if (first.x < 0) first = Qt.point(at.x, at.y)
            else if (Math.abs(at.x - first.x) + Math.abs(at.y - first.y) > 8) { root.wake(); first = Qt.point(at.x, at.y) }
        }
    }
    // velos apenas visibles arriba y abajo: el texto claro se lee sobre el cielo y sobre el agua
    Rectangle {
        width: parent.width; height: parent.height * 0.4
        gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(10/255, 24/255, 48/255, root.day ? 0.26 : 0.22) } GradientStop { position: 1; color: "transparent" } }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width; height: parent.height * 0.45
        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(10/255, 24/255, 48/255, root.day ? 0.34 : 0.3) } }
    }

    component Label: Text { color: root.text1; font.family: root.font; renderType: ui.scale === 1 ? Text.NativeRendering : Text.QtRendering }
    // texto suelto sobre la foto: siempre claro, con sombra suave
    component Loose: Item {
        id: lo
        property alias text: main.text
        property int size: 14
        property int weight: Font.Medium
        property real alpha: 0.95
        readonly property real ascent: main.baselineOffset
        implicitWidth: main.implicitWidth; implicitHeight: main.implicitHeight
        width: implicitWidth; height: implicitHeight
        Repeater {
            model: [[0, 1, 0.42], [0, 3, 0.16]]
            Label { required property var modelData; x: modelData[0]; y: modelData[1]; text: main.text; font: main.font; color: Qt.rgba(10/255, 24/255, 48/255, modelData[2]) }
        }
        Label { id: main; font.pixelSize: lo.size; font.weight: lo.weight; font.features: { "tnum": 1 } color: Qt.rgba(1, 1, 1, lo.alpha) }
    }
    component Glass: Rectangle {
        color: root.glass; radius: height / 2
        border.width: 1; border.color: root.glassEdge
    }
    component Glyph: Canvas {
        // íconos simples dibujados (sin depender de un tema de íconos en el greeter)
        property string kind
        property color ink: root.text1
        width: 18; height: 18
        onInkChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset(); c.strokeStyle = ink; c.fillStyle = ink; c.lineWidth = 1.6; c.lineCap = "round"; c.lineJoin = "round"
            const w = width, h = height
            if (kind === "power") { c.beginPath(); c.arc(w/2, h/2+1, 6.5, -Math.PI*0.3, Math.PI*1.3); c.stroke(); c.beginPath(); c.moveTo(w/2, 1.5); c.lineTo(w/2, h/2); c.stroke() }
            else if (kind === "reboot") { c.beginPath(); c.arc(w/2, h/2, 6.5, -Math.PI*0.2, Math.PI*1.6); c.stroke(); c.beginPath(); c.moveTo(w-2.5, 2.5); c.lineTo(w-2.5, 7); c.lineTo(w-7, 7); c.stroke() }
            else if (kind === "moon") { c.beginPath(); c.arc(w/2, h/2, 7, 0, Math.PI*2); c.fill(); c.globalCompositeOperation = "destination-out"; c.beginPath(); c.arc(w/2+4, h/2-3, 6, 0, Math.PI*2); c.fill() }
            else if (kind === "arrow") { c.lineWidth = 2; c.beginPath(); c.moveTo(4, h/2); c.lineTo(w-4, h/2); c.moveTo(w/2+1, 4.5); c.lineTo(w-4, h/2); c.lineTo(w/2+1, h-4.5); c.stroke() }
            else if (kind === "dots") { for (let i = 0; i < 3; i++) { c.beginPath(); c.arc(4 + i*5, h/2, 1.5, 0, Math.PI*2); c.fill() } }
            else if (kind === "lock") { c.beginPath(); c.roundedRect(3.5, 7.5, w-7, h-9.5, 2, 2); c.fill(); c.beginPath(); c.arc(w/2, 7.5, 3.6, Math.PI, 0); c.stroke() }
            else if (kind === "screen") { c.beginPath(); c.roundedRect(2, 3.5, w-4, h-7, 2.5, 2.5); c.stroke(); c.beginPath(); c.moveTo(2, 7.2); c.lineTo(w-2, 7.2); c.stroke() }
            else if (kind === "kbd") { c.beginPath(); c.roundedRect(1.5, 4.5, w-3, h-9, 2, 2); c.stroke(); for (let i = 0; i < 4; i++) c.fillRect(4 + i*3.2, 7.2, 1.6, 1.6); c.fillRect(5.5, 10.6, w-11, 1.4) }
        }
    }
    // parte pulsable de una cápsula: con ratón, Tab, Enter o Espacio
    component Tap: Rectangle {
        id: tp
        property string name: ""
        signal go()
        Accessible.role: Accessible.Button; Accessible.name: name
        radius: height / 2
        color: tm.pressed || activeFocus ? Qt.alpha(root.accent, 0.28) : tm.containsMouse ? root.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }
        activeFocusOnTab: enabled
        Keys.onPressed: e => { if (!root.awake) { root.typeBack(e); root.wake(); e.accepted = true } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { tp.go(); e.accepted = true } else root.typeBack(e) }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tp.go() }
    }

    // en pantallas 4K todo crece a la vez, en vez de quedar diminuto
    Item {
        id: ui
        scale: Math.max(1, Math.min(2, root.height / 1440))
        transformOrigin: Item.TopLeft
        width: root.width / scale; height: root.height / scale
        readonly property real k: Math.max(0.7, Math.min(1.5, height / 1080))
        opacity: root.awake ? 1 : 0
        visible: true          // el campo tiene que recibir las teclas aun dormido
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        // ── Fecha y hora ──
        Loose {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.09
            size: Math.round(26 * ui.k); weight: Font.DemiBold
            text: { const d = Qt.locale("es_CL").toString(root.now, "dddd d 'de' MMMM"); return d.charAt(0).toUpperCase() + d.slice(1) }
        }
        Loose {
            anchors { horizontalCenter: parent.horizontalCenter; top: date.bottom; topMargin: -Math.round(6 * ui.k) }
            size: Math.round(160 * ui.k); weight: Font.Bold; alpha: 1
            text: root.hour
        }

        // ── Batería ──
        Row {
            id: bat
            // necesita GreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1 (lo pone anura-sddm.conf)
            property string level: ""
            function read() {
                for (const b of ["BAT0", "BAT1", "BAT2", "BAT", "BATT", "BATC", "CMB0", "CMB1"]) {
                    const x = new XMLHttpRequest()
                    x.open("GET", "file:///sys/class/power_supply/" + b + "/capacity", false)
                    try { x.send(); if (x.responseText.trim()) { level = x.responseText.trim(); return } } catch (e) {}
                }
            }
            Component.onCompleted: read()
            Timer { interval: 60000; running: true; repeat: true; onTriggered: bat.read() }
            visible: level !== ""
            anchors { right: parent.right; rightMargin: 40; top: parent.top; topMargin: 28 }
            spacing: 8
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 26; height: 12
                Rectangle { width: 23; height: 12; radius: 3.5; color: Qt.rgba(10/255, 24/255, 48/255, 0.25); border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.95)
                    Rectangle { x: 3; y: 3; height: 6; radius: 1.5; color: "white"; width: Math.max(1.5, 17 * (parseInt(bat.level) || 0) / 100) } }
                Rectangle { x: 24; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 5; radius: 1; color: Qt.rgba(1, 1, 1, 0.95) }
            }
            Loose { anchors.verticalCenter: parent.verticalCenter; text: bat.level + " %"; size: 14; weight: Font.DemiBold }
        }

        // ── Quién eres ──
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: pill.top; bottomMargin: 18 }
            spacing: 12
            Item {
                id: avatar
                anchors.horizontalCenter: parent.horizontalCenter
                width: 104; height: 104
                readonly property bool own: root.userFace !== "" && !/default|faces\/\.face\.icon$/.test(root.userFace)
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: root.day ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.14)
                    border.width: avatar.activeFocus ? 2 : 0; border.color: "white"
                }
                Image {
                    anchors.centerIn: parent; width: 60; height: 60
                    visible: !photo.ok
                    source: "rana.png"; smooth: true; mipmap: true; fillMode: Image.PreserveAspectFit
                }
                // la foto propia, recortada en círculo
                Canvas {
                    id: photo
                    property bool ok: false
                    readonly property string src: avatar.own ? root.userFace : ""
                    anchors.fill: parent; anchors.margins: 3
                    visible: ok
                    onSrcChanged: { ok = false; if (src) loadImage(src) }
                    Component.onCompleted: if (src) loadImage(src)
                    onImageLoaded: { ok = isImageLoaded(src); requestPaint() }
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        if (!src || !isImageLoaded(src)) return
                        c.beginPath(); c.arc(width/2, height/2, width/2, 0, Math.PI*2); c.clip()
                        c.drawImage(src, 0, 0, width, height)
                    }
                }
                // con varias cuentas, un clic pasa a la siguiente
                readonly property bool many: userModel.count > 1
                function next() { root.userIndex = (root.userIndex + 1) % userModel.count; root.failed = false; pass.text = "" }
                activeFocusOnTab: many
                Keys.onPressed: e => { root.wake(); if (many && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)) { next(); e.accepted = true } else root.typeBack(e) }
                MouseArea { anchors.fill: parent; enabled: parent.many; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: { avatar.next(); pass.forceActiveFocus() } }
            }
            Loose {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 20; weight: Font.DemiBold
                readonly property string who: root.userReal || root.userLogin
                text: who.charAt(0).toUpperCase() + who.slice(1)
            }
        }

        // ── Contraseña ──
        Glass {
            id: pill
            property real nudge: 0
            anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: nudge; bottom: parent.bottom; bottomMargin: 60 }
            width: Math.max(260, Math.min(460, ui.width - 2 * (Math.max(sess.width, power.width) + 40 + 20))); height: 48
            border.width: 1.5
            border.color: root.failed ? "#EF4444" : pass.activeFocus ? Qt.alpha(root.accent, 0.75) : Qt.alpha(root.accent, 0)
            Behavior on border.color { ColorAnimation { duration: 160 } }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: pill; property: "nudge"; to: -12; duration: 50 }
                NumberAnimation { target: pill; property: "nudge"; to: 10; duration: 70 }
                NumberAnimation { target: pill; property: "nudge"; to: -6; duration: 60 }
                NumberAnimation { target: pill; property: "nudge"; to: 0; duration: 60 }
            }
            Glyph { kind: "lock"; ink: root.text2; x: 17; anchors.verticalCenter: parent.verticalCenter }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: pass.forceActiveFocus() }
            TextInput {
                id: pass
                anchors { left: parent.left; leftMargin: 46; right: go.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                echoMode: TextInput.Password; passwordCharacter: "●"; passwordMaskDelay: 0
                readOnly: root.checking
                // los puntos los dibuja `dots`, animados como en el bloqueo
                color: "transparent"; selectionColor: "transparent"; selectedTextColor: "transparent"
                font.family: root.font; font.pixelSize: 14; font.letterSpacing: 3
                onLengthChanged: dots.sync()
                focus: true; clip: true
                onTextEdited: { root.failed = false; root.wake() }
                cursorDelegate: Item {}
                Keys.onPressed: e => { const slept = !root.awake; root.wake(); if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (!slept || text) root.enter(); e.accepted = true } else if (e.key === Qt.Key_Escape) { text = ""; e.accepted = true } }
                Label { x: 0; anchors.verticalCenter: parent.verticalCenter; visible: pass.text === ""; text: "Escribe tu contraseña"; color: root.text2; font.pixelSize: 14; font.letterSpacing: 0 }
            }
            Item {
                id: dots
                anchors { left: pass.left; right: pass.right; top: parent.top; bottom: parent.bottom }
                clip: true
                readonly property int step: 14
                function sync() { while (keys.count < pass.length) keys.append({ n: 0 }); if (keys.count > pass.length) keys.remove(pass.length, keys.count - pass.length) }
                ListModel { id: keys }
                Row {
                    id: drow
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.min(0, dots.width - 4 - (pass.cursorPosition + 1) * dots.step)
                    Repeater {
                        model: keys
                        Item {
                            id: dot
                            required property int index
                            width: dots.step; height: 16
                            Rectangle {
                                anchors.centerIn: parent; width: 8; height: 8; radius: 4
                                color: dot.index >= pass.selectionStart && dot.index < pass.selectionEnd ? root.accent : root.text1
                                opacity: root.checking ? 0.5 : 1
                                NumberAnimation on scale { from: 0.2; to: 1; duration: 220; easing.type: Easing.OutBack }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: pass.activeFocus && !pass.readOnly && pass.length > 0
                    x: drow.x + pass.cursorPosition * dots.step + 1; anchors.verticalCenter: parent.verticalCenter
                    width: 2; height: 18; radius: 1; color: root.accent
                }
            }
            // se enciende cuando hay algo escrito, como en el bloqueo
            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                width: 34; height: 34; radius: 17
                color: pass.text ? root.accent : Qt.alpha(root.accent, 0)
                Behavior on color { ColorAnimation { duration: 160 } }
                scale: gm.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: 90 } }
                Glyph { kind: root.checking ? "dots" : "arrow"; ink: pass.text ? "white" : root.text2; anchors.centerIn: parent; onKindChanged: requestPaint() }
                MouseArea { id: gm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.enter() }
            }
        }
        // debajo: la ayuda, o lo que haya que avisar en una cápsula
        Item {
            readonly property string note: root.failed ? root.locked || "Contraseña incorrecta. Inténtalo de nuevo" : keyboard.capsLock ? "Bloq Mayús está activado" : ""
            anchors { horizontalCenter: parent.horizontalCenter; top: pill.bottom; topMargin: 10 }
            width: 1; height: 28
            id: help
            // el aviso y la ayuda se cruzan en vez de cambiar de golpe; el último aviso se queda escrito mientras se va
            property string last: ""
            property bool bad: false
            onNoteChanged: if (note) { last = note; bad = root.failed }
            property real noteT: note !== "" ? 1 : 0
            Behavior on noteT { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Loose { visible: help.noteT < 1; opacity: 1 - help.noteT; anchors.centerIn: parent; text: root.checking ? "Iniciando sesión…" : "Presiona Enter para iniciar sesión"; size: 13; alpha: 0.9 }
            Rectangle {
                visible: help.noteT > 0; opacity: help.noteT
                anchors.centerIn: parent; anchors.verticalCenterOffset: -6 * (1 - help.noteT)
                width: nl.implicitWidth + 24; height: 26; radius: 13
                color: help.bad ? "#B3261E" : root.day ? Qt.rgba(244/255, 248/255, 254/255, 0.94) : Qt.rgba(23/255, 28/255, 38/255, 0.94)
                Label { id: nl; anchors.centerIn: parent; text: help.last; font.pixelSize: 12; font.weight: Font.Medium; color: help.bad ? "white" : root.text1 }
            }
        }

        // ── Sesión y teclado ──
        Glass {
            id: sess
            anchors { left: parent.left; leftMargin: 40; bottom: parent.bottom; bottomMargin: 60 }
            width: sr.implicitWidth + 12; height: 48
            Row {
                id: sr
                anchors.centerIn: parent; spacing: 4
                Tap {
                    readonly property bool many: sessionModel.rowCount() > 1
                    enabled: many
                    name: "Cambiar de sesión"
                    width: s1.implicitWidth + 28; height: 36
                    onGo: root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount()
                    Row {
                        id: s1; anchors.centerIn: parent; spacing: 10
                        Glyph { kind: "screen"; anchors.verticalCenter: parent.verticalCenter }
                        Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.weight: Font.Medium
                            text: (sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) || "AnuraOS").replace(/^Hyprland.*$/, "AnuraOS") }
                    }
                }
                Tap {
                    readonly property int n: keyboard.layouts.length
                    enabled: n > 1
                    name: "Cambiar la distribución del teclado"
                    width: s2.implicitWidth + 28; height: 36
                    onGo: keyboard.currentLayout = (keyboard.currentLayout + 1) % n
                    // en Wayland sddm no informa la distribución: se lee la del sistema (la misma que usa cage)
                    property string sistema: "latam"
                    Component.onCompleted: {
                        const x = new XMLHttpRequest()
                        x.open("GET", "file:///etc/X11/xorg.conf.d/00-keyboard.conf", false)
                        try { x.send(); const m = /"XkbLayout"\s+"([^"]+)"/.exec(x.responseText); if (m) sistema = m[1] } catch (e) {}
                    }
                    Row {
                        id: s2; anchors.centerIn: parent; spacing: 10
                        Glyph { kind: "kbd"; anchors.verticalCenter: parent.verticalCenter }
                        Label { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 14; font.weight: Font.Medium
                            text: (keyboard.layouts[keyboard.currentLayout]?.shortName || parent.parent.sistema).toUpperCase() }
                    }
                }
            }
        }

        // ── Energía ──
        Glass {
            id: power
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 60 }
            width: pr.implicitWidth + 12; height: 48
            Row {
                id: pr
                anchors.centerIn: parent; spacing: 4
                Repeater {
                    model: [["moon", "Suspender", sddm.canSuspend, () => sddm.suspend()], ["reboot", "Reiniciar", sddm.canReboot, () => sddm.reboot()], ["power", "Apagar", sddm.canPowerOff, () => sddm.powerOff()]]
                    Tap {
                        required property var modelData
                        name: modelData[1]
                        width: 36; height: 36
                        enabled: modelData[2]; opacity: enabled ? 1 : 0.4
                        onGo: modelData[3]()
                        Glyph { kind: modelData[0]; anchors.centerIn: parent }
                    }
                }
            }
        }
    }

    // dormida, los botones no se ven: un clic solo despierta, nunca apaga el equipo
    MouseArea { anchors.fill: parent; enabled: !root.awake; onPressed: root.wake() }
    // sale del mismo tono que el fondo de GRUB y Plymouth (#0B0B10) con un fundido: sin salto de color
    Rectangle {
        anchors.fill: parent; color: "#0B0B10"
        NumberAnimation on opacity { from: 1; to: 0; duration: 600; easing.type: Easing.OutCubic }
        visible: opacity > 0
    }
    Component.onCompleted: pass.forceActiveFocus()
}
