import QtQuick
import "../theme"
import "../services"

// La actualización del sistema (Personalizar › Acerca de): AnuraOS es el chip del centro y sus piezas de verdad
// (kernel, gráficos, sonido, red…) están conectadas a él por pistas.
//   buscar      un pulso sale del chip hacia cada pieza y la enciende al llegar
//   encontrar   las piezas con algo pendiente quedan encendidas, con su cantidad
//   descargar   los datos corren desde esas piezas hasta el chip, que muestra el avance
//   instalar    el sentido se invierte: el chip reparte lo nuevo
//   terminar    el visto se dibuja y la onda verde recorre las pistas
// Las pistas se dibujan una vez; lo que se mueve son puntos. Nada queda en marcha si no se ve o en Modo Juego.
Rectangle {
    id: sys
    property bool shown: true
    readonly property bool live: visible && shown && !SystemStatus.gameMode
    width: 560; height: 384
    radius: Theme.radiusLg; color: Theme.cardFill

    // ── estado: el de Updates; la búsqueda se deja ver una vuelta completa ──
    readonly property string real: Updates.state
    property string st: "idle"
    property real _since: 0
    onRealChanged: {
        const left = st === "searching" && real !== "searching" ? 2400 - (Date.now() - _since) : 0
        if (left > 0) { hold.interval = left; hold.restart() } else enter(real)
    }
    Component.onCompleted: { st = real; reveal = 1; check = happy ? 1 : 0 }
    Timer { id: hold; onTriggered: sys.enter(sys.real) }
    function enter(s) {
        if (s === st) return
        st = s
        textIn.restart()
        if (s === "searching") { _since = Date.now(); reveal = 0 }
        else if (s === "found" || happy) show.restart()
        else if (s === "error") shake.restart()
        if (happy) tick.restart()
    }
    // segundos: lo que lleva la búsqueda y lo que lleva sin moverse la descarga
    property int secs: 0
    property int idle: 0
    readonly property string clock: secs > 4 ? " · " + secs + " s" : ""
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true; running: sys.visible && sys.shown && sys.moving
        onTriggered: { sys.secs = Math.round((Date.now() - Updates.since) / 1000); sys.idle = Math.round((Date.now() - StoreTask.moved) / 1000) }
    }
    readonly property bool working: st === "downloading" || st === "installing"
    readonly property bool happy: st === "none" || st === "done"
    readonly property bool moving: st === "searching" || working
    readonly property color tint: happy ? Theme.success : st === "error" ? Theme.warning : Theme.accentSolid

    property real flow: 0                     // 0 → 1 sin fin: el paso de los pulsos
    property real reveal: 1                   // 0 → 1: piezas encendidas en cascada
    property real check: 1
    property real p: working ? StoreTask.progress : 0
    Behavior on p { enabled: sys.working; NumberAnimation { duration: Motion.pulse; easing.type: Easing.OutCubic } }
    NumberAnimation on flow { running: sys.live && sys.moving; loops: Animation.Infinite; from: 0; to: 1; duration: Motion.drift }
    NumberAnimation { id: show; target: sys; property: "reveal"; from: 0; to: 1; duration: Motion.reveal }
    NumberAnimation { id: tick; target: sys; property: "check"; from: 0; to: 1; duration: Motion.pulse; easing.type: Easing.InOutCubic }
    function step(v, i) { const x = Math.max(0, Math.min(1, v * 1.9 - i * 0.128)); return 1 - Math.pow(1 - x, 3) }

    // ── las piezas: cada paquete pendiente cae en la primera que lo reconoce; el resto es la base ──
    readonly property var parts: [
        { t: "Kernel", i: "cpu-symbolic", r: /^(linux|scx|amd-ucode|intel-ucode|mkinitcpio|dkms)/ },
        { t: "Gráficos", i: "video-display-symbolic", r: /mesa|nvidia|vulkan|^libva|^libdrm|^egl|^xf86-video|^lib32-lib(gl|va)/ },
        { t: "Sonido", i: "audio-volume-high-symbolic", r: /pipewire|wireplumber|^alsa|pulse|^sof-/ },
        { t: "Red", i: "network-wireless-symbolic", r: /networkmanager|wpa_supplicant|^iw|bluez|^curl$|openssh|^ufw|avahi|wireless/ },
        { t: "Escritorio", i: "user-desktop-symbolic", r: /^(anura|ribbit|hypr|quickshell|qt[56]-|sddm|gtk[34]|xdg|aquamarine|wayland|xorg)/ },
        { t: "Seguridad", i: "security-high-symbolic", r: /openssl|gnutls|gnupg|keyring|polkit|^sudo$|ca-certificates|^pam|^nss$/ },
        { t: "Apps", i: "view-app-grid-symbolic", r: null },
        { t: "Base", i: "drive-harddisk-symbolic", r: null }
    ]
    readonly property var counts: {
        const c = [0, 0, 0, 0, 0, 0, 0, 0]
        for (const u of Updates.list) { const k = parts.findIndex(q => q.r && u.src === "repo" && q.r.test(u.n)); c[k >= 0 ? k : u.app ? 6 : 7]++ }
        return c
    }

    // ── geometría: cuatro piezas a cada lado, simétricas ──
    readonly property real cx: width / 2
    readonly property real cy: 128
    readonly property real chip: 104
    readonly property real nodeX: 150                       // distancia del centro a la pieza
    function side(i) { return i % 2 ? 1 : -1 }
    function nodeY(i) { return cy + (Math.floor(i / 2) - 1.5) * 52 }
    function pinY(i) { return cy + (Math.floor(i / 2) - 1.5) * 20 }
    function bend(i) { return chip / 2 + (Math.floor(i / 2) % 3 === 0 ? 24 : 40) }     // dónde dobla la pista
    // un punto de la pista: k = 0 en el chip, 1 en la pieza
    function along(i, k) {
        const a = bend(i) - chip / 2, b = Math.abs(nodeY(i) - pinY(i)), c = nodeX - 20 - bend(i), d = k * (a + b + c)
        const x = d < a ? chip / 2 + d : d < a + b ? bend(i) : bend(i) + d - a - b
        const y = d < a ? pinY(i) : d < a + b ? pinY(i) + Math.sign(nodeY(i) - pinY(i)) * (d - a) : nodeY(i)
        return Qt.point(cx + side(i) * x, y)
    }

    component Traces: Canvas {
        property color c
        anchors.fill: parent
        onCChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset(); g.strokeStyle = c; g.lineWidth = 2; g.lineJoin = "round"
            for (let i = 0; i < 8; i++) {
                const s = sys.side(i), bx = sys.cx + s * sys.bend(i)
                g.beginPath(); g.moveTo(sys.cx + s * sys.chip / 2, sys.pinY(i))
                g.arcTo(bx, sys.pinY(i), bx, sys.nodeY(i), 7); g.arcTo(bx, sys.nodeY(i), sys.cx + s * sys.nodeX, sys.nodeY(i), 7)
                g.lineTo(sys.cx + s * (sys.nodeX - 20), sys.nodeY(i)); g.stroke()
            }
        }
    }
    Traces { c: Theme.isDark ? Qt.rgba(1, 1, 1, 0.14) : Theme.inkA(0.14) }
    Traces { c: Theme.success; opacity: sys.happy ? 0.55 * sys.reveal : 0; visible: opacity > 0 }

    // pulsos: dos por pista, con cola; solo en las piezas que participan
    Repeater {
        model: sys.moving ? 48 : 0
        Rectangle {
            required property int index
            readonly property int part: index % 8
            readonly property int tail: Math.floor(index / 8) % 3
            readonly property real k: (sys.flow * 2 + (index >= 24 ? 0.5 : 0) + part * 0.128 - tail * 0.045 + 1) % 1
            readonly property point at: sys.along(part, sys.st === "downloading" ? 1 - k : k)
            visible: sys.st === "searching" ? index < 24 : sys.counts[part] > 0
            width: 7 - tail * 2; height: width; radius: width / 2
            x: at.x - width / 2; y: at.y - height / 2
            color: Theme.accentSolid
            opacity: (1 - tail * 0.32) * Math.min(1, k * 8, (1 - k) * 8)
        }
    }

    // ── piezas ──
    Repeater {
        model: sys.parts
        Item {
            id: node
            required property var modelData
            required property int index
            readonly property int n: sys.counts[index]
            readonly property real r: sys.step(sys.reveal, index)
            // al buscar se enciende cuando le llega el pulso y se apaga despacio
            readonly property real ping: { const k = (sys.flow * 2 + index * 0.128 + 1) % 1; return k > 0.9 ? (k - 0.9) * 10 : Math.max(0, 1 - k * 2.2) }
            readonly property real lit: sys.st === "searching" ? ping : sys.st === "found" ? (n > 0 ? r : 0) : sys.working ? (n > 0 ? 1 : 0) : sys.happy ? r : 0
            x: sys.cx + sys.side(index) * sys.nodeX - width / 2; y: sys.nodeY(index) - height / 2
            width: 40; height: 40
            scale: sys.st === "searching" ? 1 + 0.08 * ping : (sys.st === "found" && n > 0) || sys.happy ? 1 + 0.16 * Math.sin(Math.PI * r) : 1
            Rectangle { anchors.fill: parent; radius: 12; color: Theme.isDark ? Theme.surfaceHighest : Theme.surfaceLowest; border.width: 1; border.color: Theme.isDark ? Qt.rgba(1, 1, 1, 0.12) : Theme.inkA(0.12) }
            Rectangle { anchors.fill: parent; radius: 12; color: sys.tint; opacity: node.lit * (sys.st === "searching" ? 0.75 : 1) }
            Icon { anchors.centerIn: parent; themeName: node.modelData.i; size: 20; tinted: !Theme.isDark; color: node.lit > 0.5 ? "white" : Theme.textPrimary; opacity: 0.6 + 0.4 * node.lit }
            Txt {
                width: 84; y: (parent.height - height) / 2
                x: sys.side(node.index) < 0 ? -width - Theme.space2 : parent.width + Theme.space2
                horizontalAlignment: sys.side(node.index) < 0 ? Text.AlignRight : Text.AlignLeft
                text: node.modelData.t; font.pixelSize: Theme.labelSize; font.weight: node.lit > 0.5 && !sys.moving ? Font.DemiBold : Font.Medium
                color: Theme.textPrimary; opacity: 0.62 + 0.38 * node.lit
            }
            // cuántas trae
            Rectangle {
                visible: node.n > 0 && (sys.st === "found" || sys.working)
                x: parent.width - width + 7; y: -7; height: 18; width: Math.max(18, badge.implicitWidth + 10); radius: 9
                scale: sys.st === "found" ? node.r : 1
                color: Theme.isDark ? "white" : Theme.textPrimary
                Txt { id: badge; anchors.centerIn: parent; width: implicitWidth; text: node.n; font.pixelSize: 11; font.weight: Font.Bold; font.features: { "tnum": 1 }; color: Theme.isDark ? "#11151E" : "white" }
            }
        }
    }

    // ── el chip ──
    Item {
        id: core
        property real nudge: 0
        width: sys.chip; height: width; x: sys.cx - width / 2 + nudge; y: sys.cy - height / 2
        SequentialAnimation {
            id: shake; loops: 2
            NumberAnimation { target: core; property: "nudge"; to: 7; duration: Motion.shake }
            NumberAnimation { target: core; property: "nudge"; to: -7; duration: Motion.nudge }
            NumberAnimation { target: core; property: "nudge"; to: 0; duration: Motion.shake }
        }
        Repeater {
            model: 2
            Rectangle { required property int index; anchors.centerIn: parent; width: sys.chip + (index + 1) * 14; height: width; radius: 26 + (index + 1) * 7; color: Qt.alpha(sys.tint, 0.13 - index * 0.05) }
        }
        Rectangle { anchors.fill: parent; radius: 26; color: sys.working ? (Theme.isDark ? Theme.surfaceHighest : Theme.surfaceLowest) : sys.tint; border.width: sys.working ? 2 : 0; border.color: Theme.accentSolid; Behavior on color { ColorAnimation { duration: Motion.settle } } }
        AnuraLogo { anchors.centerIn: parent; size: 54; onAccent: true; visible: opacity > 0; opacity: sys.st === "searching" || sys.st === "idle" || sys.st === "found" ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
        Column {
            anchors.centerIn: parent; spacing: Theme.space2; visible: sys.working
            Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Math.round(sys.p * 100) + " %"; font.pixelSize: 24; font.weight: Font.Bold; font.features: { "tnum": 1 } }
        }
        // el visto se dibuja: primero el trazo corto, después el largo
        Item {
            anchors.fill: parent; visible: sys.happy; rotation: 45
            Rectangle { x: parent.width * 0.41; y: parent.height * 0.62; width: parent.width * 0.21 * Math.min(1, sys.check * 2.6); height: parent.width * 0.07; radius: height / 2; color: "white" }
            Rectangle { height: parent.width * 0.42 * Math.max(0, (sys.check - 0.38) / 0.62); width: parent.width * 0.07; radius: width / 2; color: "white"; visible: height > 1
                        x: parent.width * 0.62 - width; y: parent.width * 0.69 - height }
        }
        Icon { anchors.centerIn: parent; visible: sys.st === "error"; themeName: "network-offline-symbolic"; size: 40; color: "white" }
    }

    // ── textos y botones ──
    Column {
        id: texts
        property real lift: 0
        x: Theme.space6; width: parent.width - x * 2; y: 246 + lift
        spacing: Theme.space1
        readonly property int total: Updates.list.length
        readonly property int apps: sys.counts[6]
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font.pixelSize: Theme.bodySize + 7; font.weight: Font.Bold; font.features: { "tnum": 1 }
            text: ({ idle: "Actualización del sistema", searching: "Comprobando el sistema", none: "Todo está al día", error: "No se pudo completar la búsqueda",
                     found: texts.total === 1 ? "1 actualización" : Math.round(texts.total * (1 - Math.pow(1 - sys.reveal, 3))) + " actualizaciones",
                     downloading: "Descargando", installing: "Instalando", done: "Sistema actualizado" })[sys.st]
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; elide: Text.ElideRight
            text: ({ idle: "Kernel, controladores, escritorio y apps", searching: ["Consultando los repositorios", "Buscando apps instaladas", "Consultando Flathub"][Updates.step] + sys.clock, none: "No hay actualizaciones disponibles",
                     error: "Comprueba tu conexión a internet y vuelve a intentarlo", found: "Se creará un punto de restauración antes de actualizar",
                     downloading: sys.idle > 20 ? "Sin avances hace " + sys.idle + " s · comprueba tu conexión" : StoreTask.detail || "Puedes seguir usando el equipo durante la actualización",
                     installing: sys.idle > 20 ? "Este paso sigue en curso (" + sys.idle + " s) · no apagues el equipo" : "No apagues el equipo hasta que finalice la actualización",
                     done: "Si se actualizó el kernel, se usará a partir del próximo reinicio" })[sys.st]
        }
        // el avance de verdad: al buscar, un tramo por paso terminado; al descargar e instalar, el porcentaje
        Item {
            visible: sys.moving; width: parent.width; height: Theme.space3 + 6
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                spacing: Theme.space1
                Repeater {
                    model: sys.working ? 1 : 3
                    Rectangle {
                        id: seg
                        required property int index
                        readonly property bool now: !sys.working && index === Updates.step
                        width: sys.working ? 340 : (340 - Theme.space1 * 2) / 3; height: 6; radius: 3
                        color: Theme.isDark ? Qt.rgba(1, 1, 1, 0.16) : Theme.inkA(0.12)
                        Rectangle {
                            height: 6; radius: 3; color: Theme.accentSolid
                            width: sys.working ? Math.max(6, parent.width * sys.p) : seg.index < Updates.step ? parent.width : seg.now ? parent.width * 0.35 : 0
                            // el tramo en marcha va y viene: se nota que sigue vivo sin fingir un porcentaje
                            x: seg.now ? (parent.width - width) * (0.5 - 0.5 * Math.cos(sys.flow * Math.PI * 2)) : 0
                        }
                    }
                }
            }
        }
        Item { width: 1; height: Theme.space3 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
            GlassButton {
                visible: !sys.moving; onCard: true; primary: sys.st === "found" || sys.st === "idle"
                themeIcon: sys.st === "found" ? "folder-download-symbolic" : "view-refresh-symbolic"
                text: sys.st === "found" ? "Actualizar todo" : sys.st === "idle" ? "Buscar actualizaciones" : "Buscar de nuevo"
                onClicked: sys.st === "found" ? Updates.updateAll() : Updates.check(true)
            }
            GlassButton { visible: sys.st === "found"; onCard: true; text: "Ver la lista"; onClicked: Overlays.appRequested("store", "actualizaciones") }
            GlassButton { visible: sys.working && StoreTask.cancelable; onCard: true; text: "Cancelar"; onClicked: StoreTask.cancel() }
        }
        ParallelAnimation {
            id: textIn
            NumberAnimation { target: texts; property: "opacity"; from: 0; to: 1; duration: Motion.settle; easing.type: Easing.OutCubic }
            NumberAnimation { target: texts; property: "lift"; from: 12; to: 0; duration: Motion.enter; easing.type: Easing.OutCubic }
        }
    }
}
