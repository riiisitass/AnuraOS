import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import "../../theme"
import "../../components"
import "../../services"

// Red (Figma Frame 32): conexión actual con un diagrama radial
// (IP local, velocidad y señal alrededor del ícono), pestañas Wi-Fi /
// Bluetooth y debajo el estado o la lista de redes y dispositivos.
PopoverCard {
    id: pop
    name: "network"
    title: "Red"
    cardWidth: 360

    property int tab: 0
    property var info: ({ ip: "—", speed: "—", signal: "—", security: "", ssid: "" })
    property var networks: []           // [{ ssid, signal, security, inUse }]
    property string _netKey: ""
    property bool typing: false         // hay una clave a medio escribir

    onOpenChanged: if (open) { tab = 0; refresh(); ping = "…"; pinger.running = true }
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
            echo "ip=$ip"
            if [ -z "$dev" ]; then :   # sin conexión no hay cable ni señal que mostrar
            elif [ -d "/sys/class/net/$dev/wireless" ]; then
                nmcli -t -f IN-USE,SSID,SIGNAL,RATE,SECURITY dev wifi 2>/dev/null | sed -n 's/^\\*/wifi=*/p' | head -1
            else
                s=$(cat /sys/class/net/$dev/speed 2>/dev/null); [ -n "$s" ] && [ "$s" -gt 0 ] 2>/dev/null && echo "speed=$s Mbps"
                echo "signal=Cable"
            fi`]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = { ip: "—", speed: "—", signal: "—", security: "", ssid: "" }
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
                // sin cambios no se toca la lista: se perdería la clave a medio escribir
                const key = JSON.stringify(out.map(n => [n.inUse, n.ssid, n.security]))
                if (key !== pop._netKey && !pop.typing) { pop._netKey = key; pop.networks = out }
            }
        }
    }

    // Subtítulo: nombre de la red en morado
    Txt {
        width: parent.width
        topPadding: -Theme.space3
        text: SystemStatus.wired ? "Conexión por cable" : pop.info.ssid || SystemStatus.netLabel
        color: Theme.accentPurple
        font.pixelSize: Theme.labelSize + 1
        font.weight: Font.Medium
    }

    // ── Diagrama radial ──
    Item {
        id: diagram
        width: parent.width
        height: 190
        readonly property point c: Qt.point(width / 2, height / 2)

        // anillos guía
        Repeater {
            model: [150, 96]
            Rectangle {
                required property int modelData
                x: diagram.c.x - modelData / 2; y: diagram.c.y - modelData / 2
                width: modelData; height: modelData; radius: modelData / 2
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(Theme.borderSpecular, 0.5)
            }
        }
        // pulso: un anillo sale del centro y se desvanece mientras hay conexión
        Rectangle {
            id: pulse
            property real d: 52
            x: diagram.c.x - d / 2; y: diagram.c.y - d / 2
            width: d; height: d; radius: d / 2
            color: "transparent"
            border.width: 1.5
            border.color: Theme.accentPurple
            opacity: SystemStatus.online || SystemStatus.wired ? 1 - (d - 52) / 110 : 0
            NumberAnimation on d {
                // solo con el panel abierto: seguía 8 s después de cerrarlo (hasta liberarse)
                running: pop.open && !SystemStatus.gameMode
                from: 52; to: 160; duration: 2200; loops: Animation.Infinite; easing.type: Easing.OutCubic
            }
        }
        // fichas en las cuatro esquinas, del mismo ancho y pegadas a los bordes: simétricas y sin salirse
        readonly property real chipW: Math.min(124, (width - Theme.space2) / 2 - 48)
        readonly property real chipDx: c.x - chipW / 2
        readonly property real chipDy: 46
        // radios hacia las fichas
        Repeater {
            model: [ { x: -1, y: -1 }, { x: 1, y: -1 }, { x: -1, y: 1 }, { x: 1, y: 1 } ]
            Rectangle {
                required property var modelData
                readonly property real tx: modelData.x * (diagram.chipDx - diagram.chipW / 2)
                readonly property real ty: modelData.y * diagram.chipDy
                readonly property real len: Math.sqrt(tx * tx + ty * ty)
                x: diagram.c.x; y: diagram.c.y
                width: len; height: 1
                color: Qt.alpha(Theme.accentPurple, 0.55)
                transformOrigin: Item.Left
                rotation: Math.atan2(ty, tx) * 180 / Math.PI
            }
        }
        Rectangle {
            x: diagram.c.x - 26; y: diagram.c.y - 26
            width: 52; height: 52; radius: 26
            color: Theme.accentSolid
            Icon {
                anchors.centerIn: parent; size: 22; color: "white"
                themeName: SystemStatus.wired ? "network-wired-symbolic" : SystemStatus.online ? "network-wireless-signal-excellent-symbolic" : "network-offline-symbolic"
            }
        }
        Repeater {
            model: [
                { t: () => "IP local",  v: () => pop.info.ip,     x: -1, y: -1 },
                { t: () => "Velocidad", v: () => pop.info.speed,  x: 1,  y: -1 },
                { t: () => pop.ping.indexOf("·") >= 0 ? "Latencia · pérdida" : "Latencia", v: () => pop.ping, x: -1, y: 1 },
                { t: () => "Señal",     v: () => pop.info.signal, x: 1,  y: 1 }
            ]
            Rectangle {
                required property var modelData
                width: diagram.chipW
                height: 44
                x: diagram.c.x + modelData.x * diagram.chipDx - width / 2
                y: diagram.c.y + modelData.y * diagram.chipDy - height / 2
                radius: Theme.radiusXs + 2
                color: Theme.glassElevated
                border.width: 1; border.color: Theme.borderSpecular
                Column {
                    id: chipCol
                    anchors.centerIn: parent
                    width: parent.width - Theme.space3 * 2
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.t(); color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.v(); font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                }
            }
        }
    }

    // ── Pestañas ──
    Rectangle {
        width: parent.width
        height: 36
        radius: Theme.radiusXs + 2
        color: Theme.surfaceHigh
        border.width: 1; border.color: Theme.borderSpecular
        Row {
            anchors.fill: parent
            anchors.margins: 3
            Repeater {
                model: ["Wi-Fi", "Bluetooth"]
                Rectangle {
                    id: seg
                    required property string modelData
                    required property int index
                    width: parent.width / 2
                    height: parent.height
                    radius: Theme.radiusXs
                    // pestaña elegida: pastilla pastel tonal
                    color: pop.tab === index ? Theme.tonalContainer : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    // punto de estado: verde si el equipo tiene ese adaptador, gris si no
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6; height: 6; radius: 3
                            readonly property bool ok: seg.index === 0 ? SystemStatus.hasWifi : SystemStatus.btAvailable
                            color: ok ? Theme.success : Theme.textSecondary
                            opacity: ok ? 1 : 0.6
                        }
                        Txt {
                            width: implicitWidth
                            text: seg.modelData
                            font.weight: Font.Medium
                            font.pixelSize: Theme.labelSize + 1
                            color: pop.tab === seg.index ? Theme.inkOnTonal : Theme.textSecondary
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pop.tab = seg.index }
                }
            }
        }
    }

    // Estado de la conexión
    Rectangle {
        width: parent.width
        height: 40
        visible: pop.tab === 0
        radius: Theme.radiusXs + 2
        color: Theme.surfaceHigh
        border.width: 1; border.color: Theme.borderSpecular
        Txt {
            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 50
            text: !SystemStatus.online ? "Sin conexión"
                : SystemStatus.wired ? "Conectado · Cable Ethernet"
                : "Conectado · " + (pop.info.security ? "Seguridad " + pop.info.security : "Red abierta")
            font.pixelSize: Theme.labelSize + 1
        }
        Icon {
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            themeName: SystemStatus.online ? "object-select-symbolic" : "network-offline-symbolic"
            size: 16
            color: SystemStatus.online ? Theme.success : Theme.textSecondary
        }
    }

    // Redes Wi-Fi disponibles
    Txt {
        width: parent.width
        visible: pop.tab === 0 && !SystemStatus.hasWifi
        text: SystemStatus.wifiWaking ? SystemStatus.wifiWakingText : "Este equipo no tiene adaptador Wi-Fi"
        color: Theme.textSecondary
        font.pixelSize: Theme.labelSize + 1
    }
    // apagado o en modo avión: se enciende desde aquí
    Rectangle {
        width: parent.width; height: 48
        visible: pop.tab === 0 && SystemStatus.hasWifi && (pop.wifiOff || SystemStatus.wifiWaking)
        radius: Theme.radiusXs + 2; color: Theme.surfaceHigh
        Txt { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - onBtn.width - Theme.space3 * 3
              text: SystemStatus.wifiRestarting ? "Reiniciando el Wi-Fi…" : SystemStatus.wifiWaking ? "Encendiendo y buscando tu red…" : SystemStatus.airplane ? "Modo avión activado" : "El Wi-Fi está apagado" }
        GlassButton { id: onBtn; visible: !SystemStatus.wifiWaking; accent: true; text: "Encender"
                      anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                      onClicked: SystemStatus.setWifi(true) }
    }
    Txt {
        width: parent.width; horizontalAlignment: Text.AlignHCenter
        visible: pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff && !SystemStatus.wifiWaking && pop.networks.length === 0
        text: listProc.running ? "Buscando redes…" : "No hay redes a la vista"
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
    }
    GlassButton {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: pop.tab === 0 && SystemStatus.hasWifi && !pop.wifiOff && !SystemStatus.wifiWaking && pop.networks.length === 0 && !listProc.running
        themeIcon: "view-refresh-symbolic"; text: "Reiniciar el Wi-Fi"
        onClicked: SystemStatus.restartWifi()
    }
    Repeater {
        model: pop.tab === 0 && !pop.wifiOff ? pop.networks.filter(n => !n.inUse).slice(0, 5) : []
        Rectangle {
            id: net
            required property var modelData
            // primero intenta con la clave guardada; si falla y la red es protegida, pide la contraseña aquí mismo
            property bool asking: false
            property bool reveal: false
            property bool busy: false
            onAskingChanged: pop.typing = asking
            Component.onDestruction: if (asking) pop.typing = false
            function tryKey(k) { if (busy) return; busy = true; tryConn.key = k; tryConn.running = true }
            width: pop.cardWidth - Theme.space4 * 2
            height: asking ? 38 + 44 : 38
            Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            clip: true
            radius: Theme.radiusXs + 2
            color: nh.hovered || asking ? Theme.hoverTint : "transparent"
            Item {
                width: parent.width; height: 38
                Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16
                    themeName: "network-wireless-signal-" + (net.modelData.signal > 75 ? "excellent" : net.modelData.signal > 50 ? "good" : net.modelData.signal > 25 ? "ok" : "weak") + "-symbolic" }
                Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; text: net.busy ? net.modelData.ssid + " · conectando…" : net.modelData.ssid; elide: Text.ElideRight }
                Icon { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    visible: net.modelData.security !== ""; themeName: "system-lock-screen-symbolic"; size: 12; color: Theme.textSecondary }
                HoverHandler { id: nh; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: net.asking ? net.asking = false : net.tryKey("") }
            }
            Rectangle {
                x: Theme.space2; y: 38; width: parent.width - Theme.space2 * 2 - go.width - Theme.space2; height: 36; radius: Theme.radiusXs + 2
                color: Theme.glassBase; border.width: 1; border.color: pw.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
                TextInput {
                    id: pw
                    anchors { left: parent.left; right: eye.left; top: parent.top; bottom: parent.bottom; leftMargin: Theme.space3; rightMargin: Theme.space1 }
                    verticalAlignment: TextInput.AlignVCenter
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
                x: parent.width - width - Theme.space2; y: 38
                accent: true; text: "Conectar"
                enabled: pw.text.length >= 8; opacity: enabled ? 1 : 0.5
                onClicked: if (pw.text.length >= 8) net.tryKey(pw.text)
            }
            Process {
                id: tryConn
                property string key: ""
                // la clave va por la entrada y no como argumento: no se ve en la lista de procesos
                stdinEnabled: true
                command: ["anura-wifi", "conectar", net.modelData.ssid]
                onStarted: { write(key + "\n"); key = "" }
                onExited: code => {
                    net.busy = false
                    const n = net.modelData.ssid
                    if (code === 0) { net.asking = false; pw.text = ""; Notifs.toast("Conectado a " + n, "La red quedó guardada", "network-wireless-symbolic"); Overlays.close(); return }
                    if (code === 10 || code === 11) {
                        net.asking = true; pw.forceActiveFocus()
                        if (code === 10) Notifs.toast("Contraseña incorrecta", "Revisa la clave de " + n, "network-wireless-offline-symbolic")
                    } else Notifs.toast("No se pudo conectar", n + " no respondió. Acércate al router o prueba de nuevo", "network-wireless-offline-symbolic")
                }
            }
        }
    }

    // Dispositivos Bluetooth (vacío: ícono, título y pista, como el resto de estados vacíos)
    Column {
        width: parent.width
        visible: pop.tab === 1 && (!SystemStatus.btAvailable || btList.count === 0)
        spacing: Theme.space1
        topPadding: Theme.space3
        bottomPadding: Theme.space3
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            themeName: SystemStatus.btEnabled ? "bluetooth-active-symbolic" : "bluetooth-disabled-symbolic"
            size: 24; opacity: 0.55
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font.weight: Font.Medium
            text: !SystemStatus.btAvailable ? "Este equipo no tiene Bluetooth"
                : !SystemStatus.btEnabled ? "El Bluetooth está apagado" : "No hay dispositivos vinculados"
        }
        Txt {
            visible: SystemStatus.btAvailable
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize
            text: SystemStatus.btEnabled ? "Los dispositivos vinculados aparecerán aquí" : "Enciéndelo desde el Centro de control"
        }
    }
    Repeater {
        id: btList
        model: pop.tab === 1 && SystemStatus.btEnabled ? Bluetooth.devices.values.filter(d => d.paired || d.connected) : []
        Rectangle {
            id: bt
            required property var modelData
            width: pop.cardWidth - Theme.space4 * 2
            height: 40
            radius: Theme.radiusXs + 2
            color: bt.modelData.connected ? Theme.tonalContainer : bh.hovered ? Theme.hoverTint : "transparent"
            Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16; themeName: (bt.modelData.icon || "bluetooth") + "-symbolic" }
            Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; text: bt.modelData.name || bt.modelData.address }
            Txt { anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                width: implicitWidth; text: bt.modelData.connected ? "Conectado" : "Conectar"
                color: bt.modelData.connected ? Theme.success : Theme.accentPurple; font.pixelSize: Theme.labelSize }
            HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bt.modelData.connected = !bt.modelData.connected }
        }
    }

    Row {
        width: parent.width
        spacing: Theme.space2
        // sin adaptador Wi-Fi no hay redes que buscar: el botón se apaga
        GlassButton { themeIcon: "view-refresh-symbolic"; text: "Buscar"
            enabled: pop.tab === 0 ? SystemStatus.hasWifi : SystemStatus.btAvailable; opacity: enabled ? 1 : 0.4
            onClicked: pop.rescan() }
        GlassButton { themeIcon: "preferences-system-symbolic"; text: "Configuración"
            onClicked: { Overlays.close(); Quickshell.execDetached(["sh", "-c", "command -v nm-connection-editor >/dev/null && exec nm-connection-editor || exec kitty nmtui"]) } }
    }
}
