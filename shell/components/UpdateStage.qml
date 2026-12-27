import QtQuick
import Quickshell
import "../theme"
import "../services"

// La escena de las actualizaciones en la Tienda, a todo el recuadro (la del sistema es UpdateSystem.qml).
//   buscar      los logos orbitan el símbolo de AnuraOS, por delante y por detrás, con ondas de radar
//   encontrar   la órbita se cierra sobre el centro y los logos de lo pendiente salen en fila; el número sube contando
//   lista       (con `landing`) cada logo vuela a su tarjeta de la lista
//   descargar   lo pendiente vuelve a orbitar y cada logo entra al disco cuando le toca; el aro se llena
//   terminar    el visto se dibuja solo
// Todo sale de unos pocos números animados (posición, escala, opacidad); los que giran sin fin se detienen si la
// escena no se ve o en Modo Juego.
Item {
    id: stage
    property bool shown: true                 // la ventana que la contiene está a la vista
    property var landing: null                // función(i) → punto de la esquina del logo i en la lista; null: la fila se queda
    property bool landed: false               // la lista ya puede mostrarse
    readonly property bool live: visible && shown && !SystemStatus.gameMode

    // ── estado: el de Updates, pero la búsqueda se deja ver al menos un momento ──
    readonly property string real: Updates.state
    property string st: "idle"
    property string said: "idle"              // el estado del que habla el texto (cambia cuando la órbita ya se cerró)
    property real _since: 0
    onRealChanged: sync()
    Component.onCompleted: { st = said = real; settle() }
    function sync() {
        const left = st === "searching" && real !== "searching" ? 1900 - (Date.now() - _since) : 0
        if (left > 0) { hold.interval = left; hold.restart() } else enter(real)
    }
    Timer { id: hold; onTriggered: stage.enter(stage.real) }
    readonly property bool working: st === "downloading" || st === "installing"
    readonly property bool happy: st === "none" || st === "done"
    function enter(s) {
        if (s === st) return
        const from = st
        st = s
        foundSeq.stop(); orbitTo.stop()
        if (s === "searching") { _since = Date.now(); landed = false; row = 0; land = 0; say(s); orbitTo.go(1, 700, Easing.OutBack) }
        else if (s === "found" && from === "searching") foundSeq.restart()
        else if (working) { landed = false; row = 0; land = 0; say(s); if (from !== "downloading" && from !== "installing") orbitTo.go(1, 800, Easing.OutBack) }
        else { say(s); settle(); if (happy) { tick.restart(); wave.restart() } else if (s === "error") shake.restart() }
    }
    // cómo queda la escena en un estado quieto
    function settle() {
        orbit = st === "searching" || working ? 1 : 0
        row = st === "found" ? 1 : 0
        landed = st === "found" && !!landing; land = landed ? 1 : 0
        check = happy ? 1 : 0
    }
    function say(s) { if (said !== s) { said = s; textIn.restart() } }

    // ── los números que mueven todo ──
    property real orbit: 0                    // 0 recogida en el centro · 1 abierta
    property real turn: 0                     // giro de la órbita
    property real row: 0                      // 0 → 1: los logos salen a la fila (en cascada)
    property real land: 0                     // 0 → 1: de la fila a la lista (en cascada)
    property real check: 0
    property real p: working ? StoreTask.progress : 0
    Behavior on p { enabled: stage.working; NumberAnimation { duration: Motion.pulse; easing.type: Easing.OutCubic } }
    NumberAnimation on turn { running: stage.live && (stage.st === "searching" || stage.working); loops: Animation.Infinite; from: 0; to: Math.PI * 2; duration: Motion.orbit }
    NumberAnimation { id: orbitTo; target: stage; property: "orbit"; function go(v, ms, e) { to = v; duration = ms; easing.type = e; restart() } }
    NumberAnimation { id: tick; target: stage; property: "check"; from: 0; to: 1; duration: Motion.pulse; easing.type: Easing.InOutCubic }
    SequentialAnimation {
        id: foundSeq
        NumberAnimation { target: stage; property: "orbit"; to: 0; duration: Motion.enter; easing.type: Easing.InBack; easing.overshoot: 1.2 }
        ScriptAction { script: { wave.restart(); stage.say("found") } }
        NumberAnimation { target: stage; property: "row"; from: 0; to: 1; duration: Motion.reveal }
        PauseAnimation { duration: Motion.spin }
        ScriptAction { script: if (stage.landing) stage.landed = true; else foundSeq.stop() }
        NumberAnimation { target: stage; property: "land"; from: 0; to: 1; duration: Motion.reveal }
    }
    function part(v, i, n) { const w = 0.55; return Math.max(0, Math.min(1, (v - (n > 1 ? i / (n - 1) : 0) * (1 - w)) / w)) }     // turno de cada uno en la cascada
    function outBack(x) { const c = 1.5; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2) }
    function inOut(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2 }

    // ── geometría ──
    readonly property real cx: width / 2
    // en pantallas bajas todo se achica junto: el botón quedaba fuera de la ventana
    readonly property real fit: Math.max(0.6, Math.min(1, height / 560))
    readonly property real cy: height * (fit < 1 ? 0.34 : 0.4)
    readonly property real disc: 148 * fit
    readonly property real rx: Math.min(width * 0.4, 430)
    readonly property real ry: 112 * fit
    readonly property color tint: happy ? Theme.success : st === "error" ? Theme.warning : Theme.accentSolid

    readonly property int total: Updates.list.length
    readonly property int inRow: Math.min(total, 6)
    // al buscar, apps de siempre; después, lo que de verdad está pendiente
    readonly property var usual: ["librewolf", "steam", "org.xfce.thunar", "org.gnome.Loupe", "kitty", "heroic", "io.github.celluloid_player.Celluloid", "lutris"]
    readonly property bool mine: st === "found" ? row > 0 : working
    readonly property int tiles: mine ? (working ? Math.min(8, total) : inRow) : 8

    // la tarjeta de fondo
    Rectangle {
        id: plate
        anchors.fill: parent
        radius: Theme.radiusLg; color: Theme.cardFill
        opacity: 1 - Math.min(1, stage.land * 2.2)
        visible: opacity > 0
    }

    Item {
        id: field
        anchors.fill: parent
        clip: stage.land === 0
        // camino de la órbita: dos elipses tenues, dibujadas una sola vez
        Canvas {
            id: path
            width: stage.rx * 2 + 8; height: stage.ry * 2 + 8
            x: stage.cx - width / 2; y: stage.cy - height / 2
            opacity: stage.orbit * 0.9; scale: 0.6 + 0.4 * stage.orbit; visible: opacity > 0.01
            property color c: Theme.accentSolid
            onCChanged: requestPaint()
            onPaint: {
                const g = getContext("2d"); g.reset()
                for (const k of [1, 0.72]) {
                    g.save(); g.translate(width / 2, height / 2); g.scale(1, stage.ry / stage.rx); g.beginPath(); g.arc(0, 0, stage.rx * k, 0, Math.PI * 2); g.restore()
                    g.strokeStyle = Qt.alpha(c, k === 1 ? 0.34 : 0.16); g.lineWidth = 1.5; g.stroke()
                }
            }
        }
        // ondas de radar mientras busca
        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real k: (stage.turn / (Math.PI * 2) * 4 + index / 3) % 1
                visible: stage.st === "searching" && stage.orbit > 0.02
                width: stage.disc * (1 + k * 3.4); height: width; radius: width / 2
                x: stage.cx - width / 2; y: stage.cy - height / 2
                color: "transparent"; border.width: 1.5; border.color: Theme.accentSolid
                opacity: 0.42 * (1 - k) * (1 - k) * Math.min(1, stage.orbit)
            }
        }
        // onda única al encontrar o terminar
        Rectangle {
            property real k: 1
            NumberAnimation on k { id: wave; running: false; from: 0; to: 1; duration: Motion.reveal; easing.type: Easing.OutCubic }
            visible: k < 1
            width: stage.disc * (0.6 + k * 5); height: width; radius: width / 2
            x: stage.cx - width / 2; y: stage.cy - height / 2
            color: Qt.alpha(stage.tint, 0.16); border.width: 2; border.color: stage.tint
            opacity: 0.7 * (1 - k)
        }
        // datos entrando en espiral al descargar
        Repeater {
            model: 16
            Rectangle {
                required property int index
                readonly property real k: (stage.turn / (Math.PI * 2) * 5 + index * 0.0625) % 1
                readonly property real a: index * 2.4 + k * 1.5
                readonly property real r: 1 - k * k * 0.72
                visible: stage.st === "downloading"
                width: index % 3 ? 4 : 6; height: width; radius: width / 2; color: Theme.accentSolid
                x: stage.cx + Math.cos(a) * stage.rx * 0.86 * r - width / 2; y: stage.cy + Math.sin(a) * stage.ry * 1.25 * r - width / 2
                opacity: Math.sin(Math.PI * k) * 0.8
            }
        }

        // ── logos ──
        Repeater {
            model: stage.tiles
            Item {
                id: tile
                required property int index
                readonly property var app: stage.mine ? Updates.list[index] : null
                readonly property real a: index / stage.tiles * Math.PI * 2 + stage.turn
                readonly property real depth: (Math.sin(a) + 1) / 2          // 0 al fondo · 1 al frente
                // descargando: entra al disco cuando le toca
                readonly property real eaten: stage.working ? stage.inOut(Math.max(0, Math.min(1, stage.p * (stage.tiles + 0.6) - index))) : 0
                readonly property real o: stage.orbit * (1 - eaten)
                readonly property real rw: stage.part(stage.row, index, stage.inRow)
                readonly property real ld: stage.inOut(stage.part(stage.land, index, stage.inRow))
                readonly property point to: stage.landing && stage.land > 0 ? stage.landing(index) : Qt.point(0, 0)
                readonly property real size: 76
                readonly property real gap: size + 20
                readonly property real px: stage.cx + Math.cos(a) * stage.rx * o + (index - (stage.inRow + (stage.total > 6 ? 1 : 0) - 1) / 2) * gap * stage.outBack(rw) * (stage.row > 0 ? 1 : 0)
                readonly property real py: stage.cy + Math.sin(a) * stage.ry * o
                width: size; height: size
                x: px - size / 2 + (to.x + 26 - px) * ld
                y: py - size / 2 + (to.y + 26 - py) * ld - Math.sin(Math.PI * ld) * 26
                z: stage.row > 0 ? 3 : depth > 0.5 ? 3 : 1
                scale: stage.row > 0 ? (0.4 + 0.6 * stage.outBack(rw)) * (1 + (52 / size - 1) * ld) : (0.58 + 0.42 * depth) * Math.max(0, Math.min(1, o * 1.3))
                opacity: stage.row > 0 ? Math.min(1, rw * 3) : (0.4 + 0.6 * depth) * Math.max(0, Math.min(1, o * 2))
                visible: opacity > 0.01 && stage.land < 1
                Rectangle { anchors.fill: parent; radius: width * 14 / 52; color: Theme.isDark ? Theme.pressTint : Theme.inkA(0.05); opacity: stage.row > 0 ? 1 : 0 }
                Icon { anchors.centerIn: parent; themeName: tile.app ? tile.app.icon : stage.usual[tile.index]; size: Math.round(tile.size * 0.77) }
            }
        }
        // «+ N»: las que no caben en la fila
        Rectangle {
            readonly property real rw: stage.part(stage.row, 5, 6)
            readonly property real size: 76
            visible: stage.st === "found" && stage.total > 6 && opacity > 0.01
            width: size; height: size; radius: size * 14 / 52
            x: stage.cx + 3 * (size + 20) * stage.outBack(rw) - size / 2; y: stage.cy - size / 2; z: 3
            scale: 0.4 + 0.6 * stage.outBack(rw); opacity: Math.min(1, rw * 3) * (1 - Math.min(1, stage.land * 3))
            color: Theme.tonalContainer
            Txt { anchors.centerIn: parent; width: implicitWidth; text: "+" + (stage.total - 6); color: Theme.inkOnTonal; font.weight: Font.Bold; font.pixelSize: 19; font.features: { "tnum": 1 } }
        }

        // ── el disco ──
        Item {
            id: core
            z: 2
            width: stage.disc; height: width
            x: stage.cx - width / 2 + nudge; y: stage.cy - height / 2
            property real nudge: 0
            property real beat: 0                 // late suave mientras busca
            SequentialAnimation on beat {
                running: stage.live && stage.st === "searching"; loops: Animation.Infinite
                NumberAnimation { to: 1; duration: Motion.reveal; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: Motion.reveal; easing.type: Easing.InOutSine }
            }
            // al encontrar se hincha con lo que absorbió y se abre en los logos
            scale: stage.st === "found" ? Math.max(0, stage.row > 0 ? 1.12 * (1 - Math.min(1, stage.row * 3.2)) : 1 + 0.12 * (1 - stage.orbit)) : 1 + 0.04 * beat
            Behavior on scale { enabled: stage.st !== "found" && stage.st !== "searching"; NumberAnimation { duration: Motion.settle; easing.type: Easing.OutBack } }
            visible: scale > 0.01 && stage.land === 0
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: core; property: "nudge"; to: 7; duration: Motion.shake }
                NumberAnimation { target: core; property: "nudge"; to: -7; duration: Motion.nudge }
                NumberAnimation { target: core; property: "nudge"; to: 0; duration: Motion.shake }
            }
            // resplandor: tres discos, sin desenfoque
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: stage.disc + (index + 1) * stage.disc * 0.15; height: width; radius: width / 2
                    color: Qt.alpha(stage.tint, 0.13 - index * 0.035)
                }
            }
            Rectangle { anchors.fill: parent; radius: width / 2; color: stage.working ? Theme.surfaceHighest : stage.tint; Behavior on color { ColorAnimation { duration: Motion.settle } } }
            AnuraLogo { anchors.centerIn: parent; size: stage.disc * 0.5; onAccent: true; visible: opacity > 0; opacity: stage.st === "searching" || stage.st === "idle" || stage.st === "found" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
            // aro de avance con el porcentaje; al instalar, un arco corto lo recorre
            Item {
                anchors.fill: parent; visible: stage.working
                RingMeter { anchors.fill: parent; size: stage.disc; line: 7; tint: Theme.accentSolid; value: stage.p }
                Txt { anchors.centerIn: parent; width: implicitWidth; text: Math.round(stage.p * 100) + " %"; font.pixelSize: stage.disc * 0.24; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                Canvas {
                    anchors.fill: parent; anchors.margins: -12
                    visible: stage.st === "installing"
                    onPaint: { const g = getContext("2d"); g.reset(); g.lineCap = "round"; g.lineWidth = 3; g.strokeStyle = Theme.accentSolid; g.beginPath(); g.arc(width / 2, height / 2, width / 2 - 3, -0.6, 0.6); g.stroke(); g.beginPath(); g.arc(width / 2, height / 2, width / 2 - 3, Math.PI - 0.6, Math.PI + 0.6); g.stroke() }
                    rotation: stage.turn * 180 / Math.PI * 5
                }
            }
            // el visto se dibuja: primero el trazo corto, después el largo
            Item {
                anchors.fill: parent; visible: stage.happy
                rotation: 45
                readonly property real u: stage.disc * 0.07
                Rectangle { id: shortS; width: stage.disc * 0.21 * Math.min(1, stage.check * 2.6); height: parent.u; radius: height / 2; color: "white"; x: stage.disc * 0.41; y: stage.disc * 0.62 }
                Rectangle { height: stage.disc * 0.42 * Math.max(0, (stage.check - 0.38) / 0.62); width: parent.u; radius: width / 2; color: "white"; visible: height > 1
                            x: stage.disc * 0.62 - width; y: stage.disc * 0.62 + parent.u - height }
            }
            Icon { anchors.centerIn: parent; visible: stage.st === "error"; themeName: "network-offline-symbolic"; size: stage.disc * 0.36; color: "white" }
        }
    }

    // ── textos y botones ──
    Column {
        id: texts
        property real lift: 0
        width: Math.min(parent.width - Theme.space6 * 2, 560)
        x: (parent.width - width) / 2
        y: stage.cy + stage.ry + 66 * stage.fit + lift
        spacing: Theme.space2
        visible: opacity > 0.01
        opacity: fade * (1 - Math.min(1, stage.land * 3))
        property real fade: 1
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font.pixelSize: Theme.bodySize + 16; font.weight: Font.Bold; font.features: { "tnum": 1 }
            // el número sube contando mientras salen los logos
            readonly property int n: Math.round(stage.total * (stage.row >= 1 ? 1 : 1 - Math.pow(1 - stage.row, 3)))
            text: ({ idle: "Actualizaciones", searching: "Buscando actualizaciones", none: "Todo está al día", error: "No se pudo completar la búsqueda",
                     found: stage.total === 1 ? "1 actualización" : n + " actualizaciones",
                     downloading: "Descargando", installing: "Instalando", done: "Sistema actualizado" })[stage.said]
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; elide: Text.ElideRight
            font.pixelSize: Theme.bodySize + 2
            text: ({ idle: "Actualiza el sistema y las apps", searching: "Consultando los repositorios y Flathub", none: "No hay actualizaciones disponibles",
                     error: "Comprueba tu conexión a internet y vuelve a intentarlo", found: "Se creará un punto de restauración antes de actualizar",
                     downloading: "Puedes seguir usando el equipo durante la actualización", installing: "No apagues el equipo hasta que finalice la actualización",
                     done: "Si se actualizó el kernel, se usará a partir del próximo reinicio" })[stage.said]
        }
        Item { width: 1; height: Theme.space3 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space2
            GlassButton {
                visible: !stage.working && stage.said !== "searching" && !(stage.said === "found" && stage.landing)
                onCard: true; primary: stage.said === "found" || stage.said === "idle"
                themeIcon: stage.said === "found" ? "folder-download-symbolic" : "view-refresh-symbolic"
                text: stage.said === "found" ? "Actualizar todo" : stage.said === "idle" ? "Buscar actualizaciones" : "Buscar de nuevo"
                onClicked: stage.said === "found" ? Updates.updateAll() : Updates.check(true)
            }
            GlassButton { visible: stage.working && StoreTask.cancelable; onCard: true; text: "Cancelar"; onClicked: StoreTask.cancel() }
        }
        ParallelAnimation {
            id: textIn
            NumberAnimation { target: texts; property: "fade"; from: 0; to: 1; duration: Motion.settle; easing.type: Easing.OutCubic }
            NumberAnimation { target: texts; property: "lift"; from: 14; to: 0; duration: Motion.enter; easing.type: Easing.OutCubic }
        }
    }
}
