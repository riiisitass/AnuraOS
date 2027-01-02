import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import "../../theme"
import "../../components"
import "../../services"

// Red: pestañas Wi-Fi / Bluetooth. La primera muestra el camino equipo → router → internet, lo que se baja y
// sube ahora, y las redes; la segunda, los dispositivos con su batería.
PopoverCard {
    id: pop
    name: "network"
    title: "Red"
    cardWidth: 360

    property int tab: 0
    property var info: ({ ip: "—", speed: "—", signal: "—", security: "", ssid: "", dev: "" })
    readonly property bool low: height > 0 && height < 900      // pantallas bajas: menos detalles, para que todo quepa
    readonly property int few: low ? 2 : 4
    property bool all: false            // «Ver todas»: la lista entera, sin los detalles de arriba
    property var networks: []           // [{ ssid, signal, security, inUse }]
    property string _netKey: ""
    // la red que pide contraseña va arriba aunque su señal sea baja. No es un enlace directo: al cambiar se rehacen
    // las filas, y eso no puede pasar a mitad de un intento
    property string first: ""
    function place() {
        if (!open || working) return
        first = SystemStatus.askKey || SystemStatus.badKey
        if (SystemStatus.askKey !== "") networks = networks.slice()
    }
    Connections {
        target: SystemStatus
        function onAskKeyChanged() { if (SystemStatus.askKey !== "") pop.place() }
        function onBadKeyChanged() { if (SystemStatus.badKey !== "" && !pop.typing) pop.place() }
    }
    property bool typing: false         // hay una clave a medio escribir

    onOpenChanged: {
        if (open) { tab = Overlays.netTab; place(); refresh(); ping = "…"; pinger.running = true; if (tab === 1) btSearch() }
        else { btStop(); all = false; Overlays.netTab = 0; SystemStatus.askKey = ""; if (pairProc.running) pairProc.running = false }
    }
    Connections { target: Overlays; function onNetTabChanged() { if (pop.open) pop.tab = Overlays.netTab } }
    property real tabFade: 1
    NumberAnimation { id: tabSwap; target: pop; property: "tabFade"; from: 0.25; to: 1; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
    onTabChanged: if (open) { tabSwap.restart(); if (tab === 1) btSearch(); else btStop() }

    // ── Bluetooth: buscar y emparejar ──
    // la búsqueda gasta batería y estorba al audio: 30 s, y se corta al cerrar el panel o al emparejar
    readonly property bool btSearching: Bluetooth.defaultAdapter?.discovering ?? false
    function btSearch() { if (SystemStatus.btEnabled && !pairProc.running) { Bluetooth.defaultAdapter.discovering = true; btTimer.restart() } }
    function btStop() { btTimer.stop(); if (btSearching) Bluetooth.defaultAdapter.discovering = false }
    Timer { id: btTimer; interval: 30000; onTriggered: pop.btStop() }
    Connections { target: SystemStatus; enabled: pop.open && pop.tab === 1; function onBtEnabledChanged() { if (SystemStatus.btEnabled) btLater.restart() } }
    Timer { id: btLater; interval: 800; onTriggered: if (pop.open && pop.tab === 1) pop.btSearch() }
    property string pairing: ""        // dirección del que se está emparejando
    property string pairName: ""
    property string pairAsk: ""        // "" | clave | confirmar | pedir
    property string pairCode: ""
    function pair(d) {
        if (pairProc.running) return
        btStop()
        pairing = d.address; pairName = d.name || d.address; pairAsk = ""; pairCode = ""
        pairProc.running = true
    }
    Process {
        id: pairProc
        stdinEnabled: true
        command: ["anura-bluetooth", "emparejar", pop.pairing]
        stdout: SplitParser { onRead: l => { const f = l.split(" "); pop.pairAsk = f[0]; pop.pairCode = f[1] || "" } }
        onExited: code => {
            const n = pop.pairName
            pop.pairing = ""; pop.pairAsk = ""
            if (!pop.open) return
            if (code === 0) Notifs.toast("Conectado a " + n, "Se conectará automáticamente", "bluetooth-active-symbolic")
            else if (code === 3) Notifs.toast(n + " emparejado", "Selecciónalo en la lista para conectarlo", "bluetooth-active-symbolic")
            else if (code === 4) Notifs.toast("No se emparejó " + n, "El código no coincide o el dispositivo rechazó la conexión", "bluetooth-disabled-symbolic")
            else Notifs.toast("No se pudo emparejar " + n, "Acerca el dispositivo y activa el modo de emparejamiento", "bluetooth-disabled-symbolic")
        }
    }
    // latencia y pérdida hacia internet (3 paquetes a 1.1.1.1), medidas al abrir
    property string ping: "—"
    Process {
        id: pinger
        command: ["sh", "-c", "LC_ALL=C ping -c 3 -i 0.3 -W 2 -q 1.1.1.1 2>/dev/null | awk -F'[ /]' '/packet loss/{for(i=1;i<=NF;i++) if($i ~ /%$/) l=$i} /^rtt/{a=$8} END{sub(/%/,\"\",l); print (a==\"\" ? \"sin respuesta\" : int(a+0.5) \" ms\" (l+0 == 0 ? \"\" : \" · \" int(l+0.5) \" %\"))}'"]
        stdout: StdioCollector { onStreamFinished: pop.ping = text.trim() || "sin respuesta" }
    }
    readonly property bool wifiOff: !SystemStatus.wifiEnabled || SystemStatus.airplane
    // primero lo que NetworkManager ya conoce (al instante) y enseguida una búsqueda nueva; con el panel
    // abierto se repite cada 12 s. Antes se listaba una sola vez: al encender el Wi-Fi quedaba vacía.
    function refresh() { infoProc.running = true; listProc.scan = false; listProc.running = true }
    function rescan() { infoProc.running = true; if (!listProc.running) { listProc.scan = true; listProc.running = true } }
    Timer { interval: 12000; repeat: true; running: pop.open && pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff; onTriggered: pop.rescan() }
    Connections {
        target: SystemStatus
        enabled: pop.open
        function onWifiReady() { pop.refresh() }
        function onWifiEnabledChanged() { pop.refresh() }
        function onOnlineChanged() { infoProc.running = true; listProc.running = true }
        function onHasWifiChanged() { pop.refresh() }      // la tarjeta volvió (o NetworkManager se reinició)
    }

    // ip local, velocidad y señal: sin dependencias más allá de iproute2 y nmcli
    Process {
        id: infoProc
        command: ["sh", "-c", `
            ip=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \\([0-9.]*\\).*/\\1/p')
            dev=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p')
            echo "ip=$ip"; echo "dev=$dev"
            if [ -z "$dev" ]; then :   # sin conexión no hay cable ni señal que mostrar
            elif [ -d "/sys/class/net/$dev/wireless" ]; then
                nmcli -t -f IN-USE,SSID,SIGNAL,RATE,SECURITY dev wifi 2>/dev/null | sed -n 's/^\\*/wifi=*/p' | head -1
            else
                s=$(cat /sys/class/net/$dev/speed 2>/dev/null); [ -n "$s" ] && [ "$s" -gt 0 ] 2>/dev/null && echo "speed=$s Mbps"
                echo "signal=Cable"
            fi`]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = { ip: "—", speed: "—", signal: "—", security: "", ssid: "", dev: "" }
                for (const l of text.split("\n")) {
                    const i = l.indexOf("=")
                    if (l.startsWith("wifi=")) {      // el nombre de la red puede llevar «:»
                        const f = SystemStatus.nmFields(l.slice(5))
                        o.ssid = f[1] || ""; o.signal = (f[2] || "0") + " %"; o.speed = f[3] || "—"; o.security = f[4] || ""
                    } else if (i > 0 && l.slice(i + 1) !== "") o[l.slice(0, i)] = l.slice(i + 1)
                }
                pop.info = o
            }
        }
    }
    Process {
        id: listProc
        property bool scan: false
        command: ["anura-wifi", "lista"].concat(scan ? [] : ["rapida"])
        onExited: if (!scan && pop.open && !pop.wifiOff) { scan = true; Qt.callLater(() => listProc.running = true) }
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, out = []
                for (const l of text.split("\n")) {
                    const f = SystemStatus.nmFields(l)
                    if (f.length < 4 || !f[1] || seen[f[1]]) continue
                    seen[f[1]] = true
                    out.push({ inUse: f[0] === "*", ssid: f[1], signal: parseInt(f[2]) || 0, security: f[3] })
                }
                out.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal))
                // sin cambios no se toca la lista: se perdería la clave a medio escribir; conectando tampoco: se cortaba el intento
                const key = JSON.stringify(out.map(n => [n.inUse, n.ssid, n.security]))
                if (key !== pop._netKey && !pop.typing && !pop.working) { pop._netKey = key; pop.networks = out }
            }
        }
    }

    SegTabs {
        width: parent.width
        model: [SystemStatus.hasWifi || !SystemStatus.wired ? "Wi-Fi" : "Cable", "Bluetooth"]
        // punto verde si el equipo tiene ese adaptador, gris si no
        dots: [SystemStatus.hasWifi || SystemStatus.wired, SystemStatus.btAvailable]
        current: pop.tab
        onPicked: i => Overlays.netTab = pop.tab = i
    }

    property bool copied: false
    Timer { id: uncopy; interval: 1600; onTriggered: pop.copied = false }

    // ── La conexión ──
    readonly property bool fine: SystemStatus.online && !SystemStatus.noInternet
    readonly property bool lossy: fine && ping.indexOf("·") >= 0
    Column {
        width: parent.width
        visible: pop.tab === 0 && !pop.all
        opacity: pop.tabFade
        spacing: Theme.space3
        NetPath {
            width: parent.width
            live: pop.open && pop.tab === 0
            router: SystemStatus.wired || !SystemStatus.wifi ? "Router" : SystemStatus.wifi.name
            linked: SystemStatus.online; outside: pop.fine
        }
        Column {
            width: parent.width
            spacing: 2
            Txt {
                width: parent.width; elide: Text.ElideRight; font.weight: Font.DemiBold
                color: SystemStatus.noInternet ? Theme.errorInk : Theme.textPrimary
                text: !SystemStatus.online ? (SystemStatus.hasWifi && pop.wifiOff ? "Wi-Fi desactivado" : "Sin conexión")
                    : SystemStatus.noInternet ? "El router no tiene conexión a internet" : pop.lossy ? "La conexión es inestable" : "Conexión correcta"
            }
            Txt {
                width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2
                color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                text: !SystemStatus.online ? (!SystemStatus.hasWifi ? "Conecta un cable de red" : pop.wifiOff ? "Actívalo para ver las redes" : "Selecciona una red de la lista")
                    : SystemStatus.noInternet ? "Reinicia el router o contacta a tu proveedor"
                    : pop.lossy ? (SystemStatus.wired ? "Comprueba el cable o reinicia el router" : "Acércate al router o reinícialo")
                    : (SystemStatus.wired ? "Por cable" : pop.info.security ? "Red con contraseña" : "Red abierta. Evita ingresar datos confidenciales")
                      + (/^\d/.test(pop.ping) ? " · responde en " + pop.ping : "")
            }
        }
        NetTraffic { visible: SystemStatus.online && !pop.low; width: parent.width; live: pop.open && pop.tab === 0 && !pop.all && !pop.low && SystemStatus.online; dev: pop.info.dev }
        // datos sueltos; la dirección se copia con un clic
        Rectangle {
            visible: SystemStatus.online
            width: parent.width; height: 48; radius: Theme.radiusSm; color: Theme.cardFill
            Row {
                anchors { fill: parent; leftMargin: Theme.space3; rightMargin: Theme.space3 }
                Repeater {
                    model: [ { t: pop.copied ? "Copiada" : "Dirección IP", v: pop.info.ip, copy: true },
                             { t: "Enlace", v: pop.info.speed },
                             { t: SystemStatus.wired ? "Conexión" : "Señal", v: pop.info.signal } ]
                    Item {
                        id: fact
                        required property var modelData
                        readonly property bool canCopy: !!modelData.copy && pop.info.ip !== "—"
                        width: parent.width / 3; height: parent.height
                        function copy() { Quickshell.execDetached(["wl-copy", pop.info.ip]); pop.copied = true; uncopy.restart() }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.space2
                            Txt { width: parent.width; elide: Text.ElideRight; text: fact.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                            Txt { width: parent.width; elide: Text.ElideRight; text: fact.modelData.v; font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold
                                  color: factArea.containsMouse ? Theme.accentPurple : Theme.textPrimary }
                        }
                        MouseArea { id: factArea; anchors.fill: parent; enabled: fact.canCopy; hoverEnabled: enabled; cursorShape: Qt.PointingHandCursor; onClicked: fact.copy() }
                        KeyArea { visible: fact.canCopy; name: "Copiar la dirección IP"; onActivated: fact.copy() }
                    }
                }
            }
        }
    }

    // encender o apagar lo de esta pestaña
    Item {
        width: parent.width; height: 40
        visible: pop.tab === 0 ? SystemStatus.hasWifi : SystemStatus.btAvailable
        readonly property bool on: pop.tab === 0 ? !pop.wifiOff : SystemStatus.btEnabled
        Column {
            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60
            Txt { width: parent.width; text: pop.tab === 0 ? "Wi-Fi" : "Bluetooth"; font.weight: Font.DemiBold }
            Txt { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                  text: pop.tab === 0 && SystemStatus.wifiWaking ? SystemStatus.wifiWakingText : !parent.parent.on ? (SystemStatus.airplane && SystemStatus.btAvailable && SystemStatus.hasWifi ? "Desactivado por el modo avión" : "Apagado")
                      : pop.tab === 1 ? (SystemStatus.btConnected ? SystemStatus.btConnected + (SystemStatus.btConnected === 1 ? " conectado" : " conectados") : pop.btSearching ? "Buscando…" : "Encendido")
                      : listProc.running && listProc.scan ? "Buscando redes…" : pop.networks.length + (pop.networks.length === 1 ? " red disponible" : " redes disponibles") }
        }
        Switch {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            label: pop.tab === 0 ? "Wi-Fi" : "Bluetooth"
            checked: parent.on; enabled: !SystemStatus.wifiWaking; opacity: enabled ? 1 : 0.5
            onToggled: on => { if (pop.tab === 0) SystemStatus.setWifi(on); else if (SystemStatus.airplane) SystemStatus.setAirplane(false); else SystemStatus.setBluetooth(on) }
        }
    }

    // la red en uso: soltarla u olvidarla
    Rectangle {
        id: used
        visible: pop.tab === 0 && SystemStatus.wifi !== null
        width: parent.width; height: 52; radius: Theme.radiusSm; color: Theme.tonalContainer
        property bool sure: false          // olvidar pide un segundo clic
        Timer { interval: 3000; running: used.sure; onTriggered: used.sure = false }
        Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16; themeName: "network-wireless-signal-excellent-symbolic"; tinted: true; color: Theme.inkOnTonal }
        Column {
            x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - usedAct.width - Theme.space3 * 2
            Txt { width: parent.width; elide: Text.ElideRight; text: SystemStatus.wifi?.name ?? ""; font.weight: Font.Medium; color: Theme.inkOnTonal }
            Txt { width: parent.width; elide: Text.ElideRight; text: "Conectado"; font.pixelSize: Theme.labelSize; color: Theme.inkOnTonal; opacity: 0.8 }
        }
        Row {
            id: usedAct
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            spacing: Theme.space4
            Repeater {
                model: used.sure ? ["¿Quieres olvidar esta red?"] : ["Olvidar", "Desconectar"]
                Txt {
                    id: word
                    required property string modelData
                    width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                    color: used.sure ? Theme.errorInk : Theme.inkOnTonal
                    font.underline: wordArea.containsMouse
                    function go() { if (modelData === "Desconectar") SystemStatus.wifi.disconnect(); else if (used.sure) { used.sure = false; SystemStatus.wifi.forget() } else used.sure = true }
                    MouseArea { id: wordArea; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: word.go() }
                    KeyArea { name: word.modelData; onActivated: word.go() }
                }
            }
        }
    }
    // Redes Wi-Fi disponibles
    Txt {
        width: parent.width
        visible: pop.tab === 0 && !SystemStatus.hasWifi && (!SystemStatus.wired || SystemStatus.wifiWaking)
        text: SystemStatus.wifiWaking ? SystemStatus.wifiWakingText : "Este equipo no tiene adaptador Wi-Fi"
        color: Theme.textSecondary
        font.pixelSize: Theme.labelSize + 1
    }
    Txt {
        width: parent.width; horizontalAlignment: Text.AlignHCenter
        visible: pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff && !SystemStatus.wifiWaking && pop.networks.length === 0
        text: listProc.running ? "Buscando redes…" : "No se encontraron redes"
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
    }
    GlassButton {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff && !SystemStatus.wifiWaking && pop.networks.length === 0 && !listProc.running
        themeIcon: "view-refresh-symbolic"; text: "Reiniciar el Wi-Fi"
        onClicked: SystemStatus.restartWifi()
    }
    Repeater {
        model: pop.tab === 0 && !pop.wifiOff ? pop.networks.filter(n => !n.inUse).sort((a, b) => (b.ssid === pop.first) - (a.ssid === pop.first)).slice(0, pop.all ? (pop.low ? 8 : 12) : pop.few) : []
        Rectangle {
            id: net
            required property var modelData
            // primero intenta con la clave guardada; si falla y la red es protegida, pide la contraseña aquí mismo
            readonly property string ssid: modelData.ssid
            // se conectó por otro lado (o ya se despidió): sale arriba, aquí sobra
            readonly property bool current: SystemStatus.wifi?.name === ssid && !busy && !done
            visible: !current
            onCurrentChanged: if (current) { pw.text = ""; asking = false }
            property bool asking: false
            property bool reveal: false
            property bool busy: false
            property bool done: false       // conectada: visto verde un momento y se cierra el panel
            property string wrong: ""       // qué falló, escrito bajo el campo
            readonly property bool stale: SystemStatus.badKey === ssid
            onAskingChanged: { pop.typing = asking; if (asking) Qt.callLater(() => pw.forceActiveFocus()); else wrong = "" }
            onDoneChanged: pop.working = done
            onBusyChanged: { pop.working = busy; SystemStatus.joining = busy ? ssid : "" }
            Component.onDestruction: { if (asking) pop.typing = false; if (busy || done) { pop.working = false; SystemStatus.joining = "" } }
            function tryKey(k) { if (busy || done) return; wrong = ""; busy = true; tryConn.key = k; tryConn.running = true }
            // viene del aviso «¿cambió la contraseña?» o del Centro de control: el campo ya abierto
            function claim() { if (pop.open && SystemStatus.askKey === ssid) { SystemStatus.askKey = ""; asking = true } }
            Component.onCompleted: claim()
            readonly property string note: done ? "Conectado" : busy ? (tryConn.typed ? "Verificando la contraseña…" : "Conectando…")
                                         : wrong !== "" ? wrong : stale ? (asking ? "La contraseña cambió. Escribe la nueva" : "La contraseña guardada no es válida") : ""
            readonly property string hint: SystemStatus.knows(ssid) ? "Guardada" : modelData.security === "" ? "Red abierta, sin contraseña" : "Con contraseña"
            readonly property color noteInk: done ? Theme.success : busy ? Theme.accentPurple : Theme.errorInk
            width: pop.cardWidth - Theme.space4 * 2
            readonly property int head: 50
            height: head + (asking ? 44 : 0)
            Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            clip: true
            radius: Theme.radiusXs + 2
            color: done ? Qt.alpha(Theme.success, 0.14) : busy ? Qt.alpha(Theme.accentPurple, 0.14) : nh.hovered || asking ? Theme.hoverTint : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Item {
                width: parent.width; height: net.head
                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16
                    themeName: "network-wireless-signal-" + (net.modelData.signal > 75 ? "excellent" : net.modelData.signal > 50 ? "good" : net.modelData.signal > 25 ? "ok" : "weak") + "-symbolic" }
                Column {
                    x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                    Txt { width: parent.width; text: net.ssid; elide: Text.ElideRight; font.weight: net.busy || net.done ? Font.DemiBold : Font.Normal }
                    Txt { visible: text !== ""; width: parent.width; text: net.note || net.hint; elide: Text.ElideRight; color: net.note !== "" ? net.noteInk : Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: net.note !== "" ? Font.Medium : Font.Normal }
                }
                // a la derecha: candado, rueda mientras conecta, visto al lograrlo
                Spinner { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } visible: net.busy }
                Icon { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    visible: net.done; themeName: "object-select-symbolic"; size: 16; tinted: true; color: Theme.success }
                Icon { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    visible: net.modelData.security !== "" && !net.busy && !net.done; themeName: "system-lock-screen-symbolic"; size: 12; color: Theme.textSecondary }
                HoverHandler { id: nh; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { if (net.busy || net.done) return; if (net.asking) net.asking = false; else if (net.stale) net.asking = true; else net.tryKey("") } }
            }
            Rectangle {
                id: field
                x: Theme.space2; y: net.head; width: parent.width - Theme.space2 * 2 - go.width - Theme.space2; height: 36; radius: Theme.radiusXs + 2
                color: Theme.glassBase; border.width: net.busy || net.wrong !== "" ? 2 : 1
                border.color: net.done ? Theme.success : net.wrong !== "" ? Theme.error : net.busy ? Theme.accentPurple : pw.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
                // «no»: el campo se sacude con la contraseña incorrecta
                transform: Translate { id: nope }
                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: nope; property: "x"; to: -7; duration: Motion.shake }
                    NumberAnimation { target: nope; property: "x"; to: 7; duration: Motion.nudge }
                    NumberAnimation { target: nope; property: "x"; to: -4; duration: Motion.nudge }
                    NumberAnimation { target: nope; property: "x"; to: 0; duration: Motion.nudge }
                }
                TextInput {
                    id: pw
                    anchors { left: parent.left; right: eye.left; top: parent.top; bottom: parent.bottom; leftMargin: Theme.space3; rightMargin: Theme.space1 }
                    verticalAlignment: TextInput.AlignVCenter
                    readOnly: net.busy || net.done
                    selectionColor: Theme.accentSolid; selectedTextColor: "white"
                    opacity: net.busy ? 0.55 : 1
                    onTextEdited: net.wrong = ""
                    echoMode: net.reveal ? TextInput.Normal : TextInput.Password
                    color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                    clip: true
                    onAccepted: go.clicked()
                    Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: pw.text === ""; text: "Contraseña de la red"; color: Theme.textSecondary; elide: Text.ElideRight }
                }
                // ver u ocultar lo que se escribe
                IslandButton {
                    id: eye
                    width: 30; height: 30; padding: 7
                    anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                    onClicked: { net.reveal = !net.reveal; pw.forceActiveFocus() }
                    Icon { themeName: net.reveal ? "view-conceal-symbolic" : "view-reveal-symbolic"; size: 16; color: Theme.textSecondary }
                }
            }
            GlassButton {
                id: go
                x: parent.width - width - Theme.space2; y: net.head
                accent: !net.busy; primary: net.busy; text: net.done ? "Listo" : net.busy ? "Conectando" : "Conectar"
                enabled: pw.text.length >= 8 && !net.busy && !net.done; opacity: enabled || net.busy || net.done ? 1 : 0.5
                onClicked: if (pw.text.length >= 8) net.tryKey(pw.text); else if (pw.text !== "") { net.wrong = "Debe tener al menos 8 caracteres"; shake.restart() }
            }
            Timer { id: goodbye; interval: Motion.reveal; onTriggered: { pw.text = ""; net.asking = false; net.done = false; pop._netKey = ""; if (pop.open) Overlays.close(); Notifs.toast("Conectado a " + net.ssid, "La red se guardó", "network-wireless-symbolic") } }
            Process {
                id: tryConn
                property string key: ""
                property bool typed: false
                property bool saved: false      // ya tenía una contraseña guardada
                // la clave va por la entrada y no como argumento: no se ve en la lista de procesos
                stdinEnabled: true
                command: ["anura-wifi", "conectar", net.modelData.ssid]
                onStarted: { typed = key !== ""; saved = SystemStatus.knows(net.ssid); write(key + "\n"); key = "" }
                onExited: code => {
                    net.busy = false
                    const n = net.ssid
                    if (code === 0) { net.done = true; if (SystemStatus.badKey === n) SystemStatus.badKey = ""; goodbye.restart(); return }
                    if (code === 10 || code === 11) {
                        const typed = tryConn.typed
                        net.asking = true
                        if (typed) { net.wrong = "Contraseña incorrecta"; pw.selectAll(); pw.forceActiveFocus(); shake.restart() }
                        else if (tryConn.saved) SystemStatus.badKey = n
                        if (typed && !pop.open) Notifs.toast("Contraseña incorrecta", "Comprueba la contraseña de " + n, "network-wireless-offline-symbolic")
                    } else Notifs.toast("No se pudo conectar", n + " no respondió. Acércate al router e inténtalo de nuevo", "network-wireless-offline-symbolic")
                }
            }
        }
    }

    // Dispositivos Bluetooth (vacío: ícono, título y pista, como el resto de estados vacíos)
    Column {
        width: parent.width
        visible: pop.tab === 1 && (!SystemStatus.btEnabled || btList.count === 0 && btNear.count === 0)
        spacing: Theme.space1
        topPadding: Theme.space3
        bottomPadding: Theme.space3
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            themeName: SystemStatus.btEnabled ? "bluetooth-active-symbolic" : "bluetooth-disabled-symbolic"
            size: 32; opacity: 0.55
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font.weight: Font.Medium
            text: !SystemStatus.btAvailable ? "Este equipo no tiene Bluetooth"
                : !SystemStatus.btEnabled ? (SystemStatus.airplane ? "Modo avión activado" : "Bluetooth desactivado")
                : pop.btSearching ? "Buscando dispositivos…" : "No se encontraron dispositivos"
        }
        Txt {
            visible: SystemStatus.btEnabled
            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize
            text: "Activa el modo de emparejamiento en los audífonos, el control o el teclado"
        }
    }
    Repeater {
        id: btList
        model: pop.tab === 1 && SystemStatus.btEnabled ? Bluetooth.devices.values.filter(d => d.paired || d.connected) : []
        Rectangle {
            id: bt
            required property var modelData
            readonly property string kind: {
                const k = modelData.icon || ""
                return /headset|headphone/.test(k) ? "Audífonos" : /gaming/.test(k) ? "Mando" : /keyboard/.test(k) ? "Teclado" : /mouse/.test(k) ? "Mouse"
                     : /phone/.test(k) ? "Celular" : /computer/.test(k) ? "Computadora" : /audio/.test(k) ? "Parlante" : "Dispositivo"
            }
            readonly property int charge: modelData.connected && modelData.batteryAvailable ? Math.round(modelData.battery * 100) : -1
            property bool sure: false       // olvidar pide un segundo clic
            Timer { interval: 3000; running: bt.sure; onTriggered: bt.sure = false }
            width: pop.cardWidth - Theme.space4 * 2
            height: 52
            radius: Theme.radiusSm
            color: bt.modelData.connected ? Theme.tonalContainer : bh.hovered ? Theme.hoverTint : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16; themeName: bt.modelData.icon ? bt.modelData.icon + "-symbolic" : "bluetooth-active-symbolic"
                   tinted: bt.modelData.connected; color: bt.modelData.connected ? Theme.inkOnTonal : Theme.textPrimary }
            Column {
                x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - btAct.width - Theme.space3 * 2
                Txt { width: parent.width; elide: Text.ElideRight; text: bt.modelData.name || bt.modelData.address; font.weight: Font.Medium
                      color: bt.modelData.connected ? Theme.inkOnTonal : Theme.textPrimary }
                Txt { width: parent.width; elide: Text.ElideRight; font.pixelSize: Theme.labelSize
                      text: bt.kind + (bt.charge >= 0 && bt.charge <= 15 ? " · batería baja" : "")
                      color: bt.modelData.connected ? Theme.inkOnTonal : Theme.textSecondary; opacity: bt.modelData.connected ? 0.8 : 1 }
            }
            HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
            // debajo de «Olvidar»: con un TapHandler, olvidar también desconectaba
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.modelData.connected = !bt.modelData.connected }
            Row {
                id: btAct
                anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                // «Olvidar» a la izquierda del estado: a la derecha aparecía justo donde se iba a tocar «Conectar»
                Txt { visible: bh.hovered || bt.sure; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                      text: bt.sure ? "¿Olvidar? Confirmar" : "Olvidar"; color: Theme.errorInk; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                      MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: if (bt.sure) bt.modelData.forget(); else bt.sure = true } }
                Txt { visible: !bt.sure; anchors.verticalCenter: parent.verticalCenter
                      width: implicitWidth
                      text: bt.modelData.state === BluetoothDeviceState.Connecting ? "Conectando…" : bt.modelData.connected ? "Conectado" : "Conectar"
                      color: bt.modelData.connected ? Theme.inkOnTonal : Theme.accentPurple; font.pixelSize: Theme.labelSize }
                RingMeter { visible: bt.charge >= 0; anchors.verticalCenter: parent.verticalCenter; size: 30; value: bt.charge / 100; label: bt.charge
                            tint: bt.charge <= 15 ? Theme.error : Theme.success }
            }
        }
    }
    // cerca y sin emparejar; los que solo muestran su dirección (balizas, televisores del vecino) no se listan
    Txt { visible: btNear.count > 0; width: parent.width; text: pop.btSearching ? "Cerca · buscando…" : "Cerca"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
    Repeater {
        id: btNear
        model: pop.tab === 1 && SystemStatus.btEnabled
             ? Bluetooth.devices.values.filter(d => d.address === pop.pairing || !d.paired && !d.connected && d.name && !/^([0-9a-f]{2}[-:]){5}/i.test(d.name)).slice(0, 6) : []
        Rectangle {
            id: nr
            required property var modelData
            readonly property bool mine: pop.pairing === modelData.address
            readonly property bool asking: mine && pop.pairAsk !== ""
            width: pop.cardWidth - Theme.space4 * 2
            height: asking ? 40 + askCol.implicitHeight + Theme.space3 : 40
            Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            clip: true
            radius: Theme.radiusXs + 2
            color: nrh.hovered || mine ? Theme.hoverTint : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            HoverHandler { id: nrh; cursorShape: Qt.PointingHandCursor }
            Item {
                width: parent.width; height: 40
                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16; themeName: nr.modelData.icon ? nr.modelData.icon + "-symbolic" : "bluetooth-active-symbolic" }
                Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 150; elide: Text.ElideRight; text: nr.modelData.name }
                Txt { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                      width: implicitWidth; text: nr.mine ? "Cancelar" : "Emparejar"; opacity: pop.pairing === "" || nr.mine ? 1 : 0.4
                      color: Theme.accentPurple; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                TapHandler { onTapped: if (nr.mine) { nr.modelData.cancelPair(); pairProc.running = false } else pop.pair(nr.modelData) }
            }
            Column {
                id: askCol
                x: Theme.space3; y: 40; width: parent.width - Theme.space3 * 2
                spacing: Theme.space2
                visible: nr.asking
                Txt { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                      text: pop.pairAsk === "clave" ? "Escribe este código en el dispositivo y presiona Enter:"
                          : pop.pairAsk === "confirmar" ? "¿El dispositivo muestra este código?" : "Escribe el código que muestra el dispositivo:" }
                Txt { visible: pop.pairAsk !== "pedir"; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pop.pairCode
                      font.pixelSize: 24; font.weight: Font.DemiBold; font.letterSpacing: 4; font.features: { "tnum": 1 } }
                Rectangle {
                    visible: pop.pairAsk === "pedir"
                    onVisibleChanged: if (visible) codeIn.forceActiveFocus()
                    width: parent.width; height: 36; radius: Theme.radiusXs + 2
                    color: Theme.glassBase; border.width: 1; border.color: Theme.borderSpecular
                    TextInput { id: codeIn; anchors.fill: parent; anchors.margins: Theme.space2; verticalAlignment: TextInput.AlignVCenter; maximumLength: 16
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                onAccepted: if (text) { pairProc.write(text + "\n"); text = ""; pop.pairAsk = "" } }
                }
                Row {
                    visible: pop.pairAsk === "confirmar"
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                    GlassButton { text: "No"; onClicked: { pairProc.write("no\n"); pop.pairAsk = "" } }
                    GlassButton { accent: true; text: "Sí, es el mismo"; onClicked: { pairProc.write("si\n"); pop.pairAsk = "" } }
                }
            }
        }
    }

    Row {
        width: parent.width
        spacing: Theme.space2
        // sin adaptador no hay nada que buscar: el botón no sale
        GlassButton { themeIcon: "view-refresh-symbolic"; text: "Buscar"
            visible: pop.tab === 0 ? SystemStatus.hasWifi && !pop.wifiOff : SystemStatus.btAvailable && SystemStatus.btEnabled
            enabled: pop.tab === 0 ? SystemStatus.hasWifi : SystemStatus.btEnabled && !pop.btSearching; opacity: enabled ? 1 : 0.4
            onClicked: pop.tab === 0 ? pop.rescan() : pop.btSearch() }
        GlassButton { visible: pop.tab === 1 && SystemStatus.btAvailable && !SystemStatus.airplane; themeIcon: "system-reboot-symbolic"
            text: SystemStatus.btRestarting ? "Reiniciando…" : "Reiniciar"; label: "Reiniciar el Bluetooth"
            enabled: !SystemStatus.btRestarting; opacity: enabled ? 1 : 0.4; onClicked: SystemStatus.restartBluetooth() }
        GlassButton {
            readonly property int more: pop.networks.filter(n => !n.inUse).length - pop.few
            visible: pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff && more > 0
            text: pop.all ? "Ver menos" : "Ver " + more + " más"
            onClicked: pop.all = !pop.all
        }
        GlassButton { visible: pop.tab === 0; themeIcon: "preferences-system-symbolic"; text: "Opciones"
            onClicked: { Overlays.close(); Quickshell.execDetached(["sh", "-c", "command -v nm-connection-editor >/dev/null && exec nm-connection-editor || exec kitty nmtui"]) } }
    }
}
