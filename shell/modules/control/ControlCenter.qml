import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import "../../theme"
import "../../components"
import "../../services"

// Centro de control + notificaciones (Figma Frame 9). Se abre con la campana.
// Arriba: ajustes rápidos, brillo, volumen, reproductor, captura y grabación.
// Debajo, fuera de la tarjeta: las notificaciones como tarjetas sueltas.
OverlayWindow {
    id: win
    name: "control"
    working: wifiConn.running      // conectar tarda hasta 25 s

    readonly property int cardWidth: 448
    readonly property real cardX: width - cardWidth - Theme.barMargin
    readonly property bool recording: SystemStatus.recording
    // refresca «hace N min» mientras el panel está abierto
    QtObject { id: clock; property bool tick: false }
    Timer { interval: 30000; repeat: true; running: win.open; onTriggered: { clock.tick = !clock.tick; SystemStatus.refreshPhones() } }
    onOpenChanged: if (open) SystemStatus.refreshPhones(); else { expanded = ""; editing = false }
    property bool editing: false      // «Editar controles»
    // subpanel desplegado bajo la fila de conectividad: "" | "wifi" | "bt" | "mic"
    property string expanded: ""
    function toggleExpand(k) { expanded = expanded === k ? "" : k; if (expanded === "wifi") { wifiList.scan = false; wifiList.running = true } }
    Connections { target: SystemStatus; function onWifiReady() { if (win.expanded === "wifi") wifiList.running = true } }
    property var wifiNets: []
    Process {
        id: wifiList
        // primero lo que ya se conoce (al instante) y enseguida una búsqueda nueva
        property bool scan: false
        command: ["anura-wifi", "lista"].concat(scan ? [] : ["rapida"])
        onExited: { if (!scan && win.expanded === "wifi") { scan = true; Qt.callLater(() => wifiList.running = true) } else scan = false }
        stdout: StdioCollector { onStreamFinished: {
            const seen = {}, l = []
            for (const line of text.split("\n")) {
                const f = SystemStatus.nmFields(line)
                if (f.length < 4 || !f[1] || seen[f[1]]) continue
                seen[f[1]] = true
                l.push({ inUse: f[0] === "*", ssid: f[1], signal: parseInt(f[2]) || 0, secure: f[3] !== "" && f[3] !== "--" })
            }
            win.wifiNets = l.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal)).slice(0, 8)
        } }
    }
    // conectar desde la lista: las guardadas y las abiertas al instante; si pide contraseña, el panel de Red
    Process {
        id: wifiConn
        property string ssid: ""
        property bool secure: false
        stdinEnabled: true
        command: ["anura-wifi", "conectar", ssid]
        onStarted: { SystemStatus.joining = ssid; write("\n") }
        // 10 y 11: falta la clave o cambió. Cualquier otro fallo (fuera de alcance…) no toca la red guardada
        onExited: code => {
            const n = ssid
            SystemStatus.joining = ""
            if ((code === 10 || code === 11) && win.open) SystemStatus.typeKey(n)
            else if (code === 10 || code === 11) Notifs.toast("Se requiere la contraseña", "Escríbela en el panel de Red para conectarte a " + n, "network-wireless-offline-symbolic",
                                                              { actions: [{ t: "Escribirla", a: () => SystemStatus.typeKey(n) }], tap: () => SystemStatus.typeKey(n) })
            else if (code !== 0) Notifs.toast("No se pudo conectar", ssid + " no respondió", "network-wireless-offline-symbolic")
            wifiList.running = true
        }
    }

    component SliderRow: Row {
        id: sr
        property string themeIcon: ""
        property string label: ""
        property real value: 0
        property string note: ""          // en vez del porcentaje
        signal moved(real v)
        signal iconClicked()
        spacing: Theme.space3
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: Theme.radiusFull
            color: icoMa.containsMouse ? Theme.pressTint : Theme.hoverTint
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            border.width: 1; border.color: Theme.innerBorder
            Icon { anchors.centerIn: parent; themeName: sr.themeIcon; size: 16; color: Theme.textPrimary }
            MouseArea { id: icoMa; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sr.iconClicked() }
            KeyArea { name: sr.label; radius: Theme.radiusFull; onActivated: sr.iconClicked() }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 32 - sr.spacing
            spacing: 2
            Item {
                width: parent.width; height: 18
                Txt {
                    anchors { left: parent.left; right: srPct.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    text: sr.label
                    font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                Txt {
                    id: srPct
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: implicitWidth
                    text: sr.note || Math.round(Math.max(0, Math.min(1, sr.value)) * 100) + " %"
                    font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                    color: Theme.textSecondary
                }
            }
            QSlider {
                width: parent.width
                value: sr.value
                onMoved: v => sr.moved(v)
            }
        }
    }

    function shot() { Overlays.capture() }
    function toggleRecord() {
        if (!recording) Overlays.close()
        SystemStatus.toggleRecord()
    }

    Item {
        id: stack
        x: win.cardX
        y: win.topZone + Theme.space2
        width: win.cardWidth
        height: win.height - y - win.bottomZone
        opacity: win.shown ? 1 : 0
        property real dy: win.shown ? 0 : -8
        scale: win.shown ? 1 : 0.98
        transformOrigin: Item.TopRight
        transform: Translate { y: stack.dy }
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on dy { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        GlassPanel {
            id: card
            elevated: true
            blockInput: true
            // cristal ahumado como la barra y los widgets (el overlay tiene blur); más denso que ellos para leerse
            tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
            borderColor: Theme.panelBorder
            veil: Prefs.blurIslands
            radius: Theme.radiusXl
            width: parent.width
            // si no cabe (pantallas chicas o la lista de Wi-Fi abierta) se desplaza y deja lugar a los avisos
            height: Math.min(col.implicitHeight + Theme.space4 * 2, stack.height - (Notifs.count > 1 ? 212 : Notifs.count > 0 ? 140 : 0))

            Flickable {
            anchors.fill: parent
            contentHeight: col.implicitHeight + Theme.space4 * 2
            interactive: contentHeight > height + 1
            clip: interactive
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: col
                x: Theme.space4; y: Theme.space4
                width: card.width - Theme.space4 * 2
                spacing: Theme.space3

                Item {
                    width: parent.width; height: 32
                    Txt {
                        id: ccTitle
                        anchors { left: parent.left; right: ccEdit.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                        text: win.editing ? "Editar controles" : "Centro de control"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        id: ccEdit
                        anchors { right: ccGear.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                        width: win.editing ? edT.implicitWidth + 24 : Theme.hitSize; height: Theme.hitSize; radius: Theme.radiusFull
                        color: win.editing ? Theme.accentSolid : edM.containsMouse ? Theme.pressTint : Theme.hoverTint
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        border.width: win.editing ? 0 : 1; border.color: Theme.innerBorder
                        Icon { visible: !win.editing; anchors.centerIn: parent; themeName: "document-edit-symbolic"; size: 15 }
                        Txt { id: edT; visible: win.editing; anchors.centerIn: parent; width: implicitWidth; text: "Listo"; color: "white"; font.weight: Font.DemiBold; font.pixelSize: Theme.labelSize }
                        MouseArea { id: edM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.editing = !win.editing }
                        KeyArea { name: win.editing ? "Terminar de editar controles" : "Editar controles"; radius: Theme.radiusFull; onActivated: win.editing = !win.editing }
                    }
                    // atajo a Personalizar, donde están el resto de los ajustes
                    Rectangle {
                        id: ccGear
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: Theme.hitSize; height: Theme.hitSize; radius: Theme.radiusFull
                        color: gearM.containsMouse ? Theme.pressTint : Theme.hoverTint
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        border.width: 1; border.color: Theme.innerBorder
                        Icon { anchors.centerIn: parent; themeName: "preferences-system-symbolic"; size: 15 }
                        MouseArea { id: gearM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { Overlays.close(); Overlays.app("personalizar", "resumen") } }
                        KeyArea { name: "Abrir Personalizar"; radius: Theme.radiusFull; onActivated: { Overlays.close(); Overlays.app("personalizar", "resumen") } }
                    }
                }

                UsageCard { width: parent.width }

                // ── Fila única de conectividad (sin caja pesada alrededor) ──
                Row {
                    width: parent.width
                    readonly property real cellW: width / 4
                    Repeater {
                        model: [
                            // sin tarjeta Wi-Fi pero con cable: la conexión que sí hay, en vez de un Wi-Fi apagado
                            !SystemStatus.hasWifi && SystemStatus.wired ? { t: "Cable", i: "network-wired-symbolic", av: () => true, on: () => true, a: () => Overlays.open("network"), more: "network" } :
                            { t: SystemStatus.wifi ? SystemStatus.wifi.name : "Wi-Fi", i: "network-wireless-symbolic", av: () => SystemStatus.hasWifi && !SystemStatus.airplane,
                              on: () => SystemStatus.hasWifi && SystemStatus.wifiEnabled && !SystemStatus.airplane, a: () => SystemStatus.setWifi(!SystemStatus.wifiEnabled), more: "network", x: "wifi" },
                            { t: SystemStatus.btConnected > 0 ? SystemStatus.btConnected + " conect." : "Bluetooth", i: "bluetooth-active-symbolic",
                              av: () => SystemStatus.btAvailable && !SystemStatus.airplane, on: () => SystemStatus.btEnabled && !SystemStatus.airplane, a: () => SystemStatus.setBluetooth(!SystemStatus.btEnabled), x: "bt" },
                            { t: "Modo avión", i: "airplane-mode-symbolic", av: () => true, on: () => SystemStatus.airplane, a: () => SystemStatus.setAirplane(!SystemStatus.airplane) },
                            { t: SystemStatus.micMuted ? "Silenciado" : "Micrófono", i: SystemStatus.micMuted ? "microphone-disabled-symbolic" : "audio-input-microphone-symbolic",
                              av: () => SystemStatus.hasMic, on: () => SystemStatus.hasMic && !SystemStatus.micMuted, a: () => SystemStatus.toggleMic(), more: "volume", x: "mic" }
                        ]
                        Column {
                            id: cb
                            required property var modelData
                            readonly property bool on: modelData.on()
                            readonly property bool av: modelData.av()
                            width: parent.cellW; spacing: Theme.space1 + 2
                            opacity: av ? 1 : 0.45
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 44; height: 44; radius: 22
                                // apagado: plano tonal. Encendido: en oscuro, pastilla del acento; en claro, el acento
                                // relleno (el tonal pastel quedaba más pálido que los apagados sobre el vidrio claro)
                                color: cb.on ? (Theme.isDark ? (cbHover.hovered ? Theme.tonalContainerHover : Theme.tonalContainer)
                                                             : (cbHover.hovered ? Qt.darker(Theme.accentPurple, 1.12) : Theme.accentPurple))
                                             : cbHover.hovered ? Theme.surfaceHighest : Theme.surfaceHigh
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                property real s: cbTap.pressed ? 0.92 : 1
                                scale: s
                                Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: Motion.qtEpsilon } }
                                Icon { anchors.centerIn: parent; themeName: cb.modelData.i; size: 18; tinted: cb.on && !Theme.isDark; color: cb.on ? (Theme.isDark ? Theme.inkOnTonal : "#FFFFFF") : Theme.textPrimary }
                                HoverHandler { id: cbHover; cursorShape: cb.av ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                TapHandler { id: cbTap; enabled: cb.av; onTapped: cb.modelData.a() }
                                // clic derecho: el panel completo (redes Wi-Fi o micrófonos)
                                TapHandler { acceptedButtons: Qt.RightButton; enabled: !!cb.modelData.more; onTapped: Overlays.open(cb.modelData.more) }
                                KeyArea { enabled: cb.av; name: cb.modelData.t; role: Accessible.CheckBox; checked: cb.on; radius: 22; onActivated: cb.modelData.a() }
                            }
                            // el nombre despliega su lista debajo (redes, dispositivos o micrófonos), con una flecha que gira
                            Item {
                                width: parent.width; height: cbLabel.implicitHeight
                                readonly property bool canExpand: !!cb.modelData.x && cb.av
                                readonly property bool isOpen: win.expanded === cb.modelData.x && !!cb.modelData.x
                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.min(parent.width, cbLabel.implicitWidth + (parent.canExpand ? 12 : 0))
                                    spacing: 2
                                    Txt {
                                        id: cbLabel
                                        width: parent.width - (parent.parent.canExpand ? 12 : 0)
                                        horizontalAlignment: Text.AlignHCenter
                                        text: cb.modelData.t
                                        font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                                        color: cb.on || parent.parent.isOpen ? Theme.textPrimary : Theme.textSecondary
                                        elide: Text.ElideRight
                                    }
                                    Icon {
                                        visible: parent.parent.canExpand
                                        anchors.verticalCenter: parent.verticalCenter
                                        themeName: "pan-down-symbolic"; size: 10; color: Theme.textSecondary
                                        rotation: parent.parent.isOpen ? 180 : 0
                                        Behavior on rotation { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                                    }
                                }
                                HoverHandler { enabled: parent.canExpand; cursorShape: Qt.PointingHandCursor }
                                TapHandler { enabled: parent.canExpand; onTapped: win.toggleExpand(cb.modelData.x) }
                            }
                        }
                    }
                }

                // ── Subpanel desplegable: redes Wi-Fi, Bluetooth o micrófonos, dentro de la misma tarjeta ──
                Item {
                    id: sub
                    width: parent.width
                    height: win.expanded !== "" ? subCol.implicitHeight : 0
                    visible: height > 0.5
                    clip: true
                    Behavior on height { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                    // el contenido se queda mientras se cierra, para que se pliegue con él
                    property string kind: ""
                    Connections { target: win; function onExpandedChanged() { if (win.expanded !== "") sub.kind = win.expanded } }
                    Column {
                        id: subCol
                        width: parent.width
                        spacing: 2
                        opacity: win.expanded !== "" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }

                        // Wi-Fi
                        Repeater {
                            model: sub.kind === "wifi" ? win.wifiNets : []
                            SubRow {
                                required property var modelData
                                icon: modelData.signal > 66 ? "network-wireless-signal-excellent-symbolic" : modelData.signal > 40 ? "network-wireless-signal-good-symbolic" : "network-wireless-signal-weak-symbolic"
                                label: modelData.ssid
                                detail: modelData.inUse ? "Conectado" : wifiConn.running && wifiConn.ssid === modelData.ssid ? "Conectando…" : modelData.secure ? "Protegida" : "Abierta"
                                active: modelData.inUse
                                onClicked: if (!modelData.inUse && !wifiConn.running) { wifiConn.ssid = modelData.ssid; wifiConn.secure = modelData.secure; wifiConn.running = true }
                            }
                        }
                        Txt { visible: sub.kind === "wifi" && win.wifiNets.length === 0; width: parent.width; topPadding: Theme.space2; bottomPadding: Theme.space2
                              horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                              text: SystemStatus.wifiWaking ? SystemStatus.wifiWakingText : !SystemStatus.wifiEnabled || SystemStatus.airplane ? "Wi-Fi desactivado" : wifiList.running ? "Buscando redes…" : "No se encontraron redes" }

                        // Bluetooth: emparejados (clic conecta o desconecta)
                        Repeater {
                            model: sub.kind === "bt" ? Bluetooth.devices.values.filter(d => d.paired || d.connected) : []
                            SubRow {
                                required property var modelData
                                icon: (modelData.icon || "") !== "" ? modelData.icon + "-symbolic" : "bluetooth-active-symbolic"
                                label: modelData.name || modelData.address
                                detail: modelData.connected ? (modelData.batteryAvailable ? "Conectado · " + Math.round(modelData.battery * 100) + " %" : "Conectado") : "Desconectado"
                                active: modelData.connected
                                onClicked: modelData.connected = !modelData.connected
                            }
                        }
                        Txt { visible: sub.kind === "bt" && !Bluetooth.devices.values.some(d => d.paired || d.connected); width: parent.width; topPadding: Theme.space2; bottomPadding: Theme.space2
                              horizontalAlignment: Text.AlignHCenter; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                              text: "No hay dispositivos emparejados" }

                        // Micrófonos: cuál usar
                        Repeater {
                            model: sub.kind === "mic" ? Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio) : []
                            SubRow {
                                required property var modelData
                                icon: "audio-input-microphone-symbolic"
                                label: modelData.description || modelData.nickname || modelData.name
                                detail: Pipewire.defaultAudioSource === modelData ? "En uso" : ""
                                active: Pipewire.defaultAudioSource === modelData
                                onClicked: Pipewire.preferredDefaultAudioSource = modelData
                            }
                        }

                        // el panel completo, por si hace falta más (contraseña, buscar dispositivos, volumen por app)
                        Txt {
                            width: parent.width; topPadding: Theme.space1; bottomPadding: Theme.space2
                            horizontalAlignment: Text.AlignRight
                            text: sub.kind === "wifi" ? "Ajustes de red" : sub.kind === "bt" ? "Ajustes de Bluetooth" : "Ajustes de sonido"
                            color: moreH.hovered ? Theme.accentPurple : Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                            HoverHandler { id: moreH; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: { Overlays.netTab = sub.kind === "bt" ? 1 : 0; Overlays.open(sub.kind === "mic" ? "volume" : "network") } }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.dividerColor }

                // ── Ajustes rápidos: los que elegiste, en tu orden («Editar controles») ──
                QuickGrid { width: parent.width; editing: win.editing }

                Rectangle { width: parent.width; height: 1; color: Theme.dividerColor }

                // ── Deslizadores finos de vidrio: brillo y volumen ──
                SliderRow {
                    visible: SystemStatus.hasBacklight
                    width: parent.width
                    themeIcon: "display-brightness-symbolic"
                    label: "Brillo"
                    value: SystemStatus.brightness
                    onMoved: v => SystemStatus.setBrightness(v)
                }
                SliderRow {
                    width: parent.width
                    themeIcon: SystemStatus.muted || SystemStatus.volume <= 0.001 ? "audio-volume-muted-symbolic"
                             : SystemStatus.volume < 0.34 ? "audio-volume-low-symbolic" : SystemStatus.volume < 0.67 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic"
                    label: SystemStatus.sinks.length > 1 ? SystemStatus.sinkName(SystemStatus.defaultSink) : "Volumen"
                    value: SystemStatus.muted ? 0 : SystemStatus.volume
                    note: SystemStatus.muted ? "Silenciado" : ""
                    onMoved: v => SystemStatus.setVolume(v)
                    onIconClicked: SystemStatus.toggleMute()
                }

                MediaCard { width: parent.width }

                // Tu celular (KDE Connect): batería de cada teléfono emparejado y al alcance; clic abre KDE Connect
                Repeater {
                    model: Prefs.phone ? SystemStatus.phones : []
                    Rectangle {
                        id: phoneRow
                        required property var modelData
                        width: parent.width; height: 52; radius: Theme.radiusMd
                        color: phMa.containsMouse ? Theme.hoverTint : Theme.cardFill
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "phone-symbolic"; size: 20; color: Theme.textPrimary }
                        Column {
                            x: Theme.space3 + 20 + Theme.space3; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - batt.width - Theme.space3 * 2
                            Txt { width: parent.width; text: phoneRow.modelData.nombre; font.weight: Font.DemiBold }
                            Txt { width: parent.width; text: phoneRow.modelData.cargando ? "Cargando" : "Conectado"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                        }
                        Row {
                            id: batt
                            visible: phoneRow.modelData.bateria >= 0
                            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                            spacing: Theme.space2
                            // barra de batería: se pone ámbar bajo 20 %
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28; height: 12; radius: 4; color: "transparent"; border.width: 1; border.color: Theme.textSecondary
                                Rectangle {
                                    x: 2; y: 2; height: parent.height - 4; radius: 2
                                    width: (parent.width - 4) * Math.max(0, Math.min(100, phoneRow.modelData.bateria)) / 100
                                    color: phoneRow.modelData.cargando ? Theme.success : phoneRow.modelData.bateria < 20 ? Theme.warning : Theme.textPrimary
                                }
                            }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: phoneRow.modelData.bateria + " %"; font.features: { "tnum": 1 } }
                        }
                        MouseArea { id: phMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { Quickshell.execDetached(["kdeconnect-app"]); Overlays.close() } }
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.space2
                    readonly property real half: (width - spacing) / 2
                    GlassButton {
                        width: parent.half; height: 42; radius: Theme.radiusMd
                        themeIcon: "camera-photo-symbolic"
                        text: "Captura de pantalla"
                        onClicked: win.shot()
                    }
                    GlassButton {
                        width: parent.half; height: 42; radius: Theme.radiusMd
                        danger: win.recording
                        themeIcon: "media-record-symbolic"
                        iconTint: Theme.error
                        iconPulse: win.recording
                        text: win.recording ? "Detener grabación" : "Grabar pantalla"
                        onClicked: win.toggleRecord()
                    }
                }
            }
            }
        }

        // ── Notificaciones ──
        Item {
            id: notifHead
            // sin avisos y sin lugar, la tarjeta «Todo al día» no se muestra a medias
            readonly property bool fits: y + 72 <= stack.height
            visible: Notifs.count > 0
            anchors.top: card.bottom
            anchors.topMargin: Theme.space4
            width: parent.width
            height: 26
            // los títulos van en cápsulas de vidrio: nunca texto suelto sobre ventanas o fondos
            GlassPanel {
                anchors.verticalCenter: parent.verticalCenter
                width: notifTitle.implicitWidth + 24; height: 26
                implicitWidth: 0; implicitHeight: 0
                radius: 13
                tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
                borderColor: Theme.panelBorder
                Txt {
                    id: notifTitle
                    anchors.centerIn: parent
                    text: "Notificaciones · " + Notifs.count
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }
            }
            GlassPanel {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                visible: Notifs.count > 0
                width: clearBtn.implicitWidth + 24; height: 26
                implicitWidth: 0; implicitHeight: 0
                radius: 13
                tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
                borderColor: Theme.panelBorder
                Txt {
                    id: clearBtn
                    anchors.centerIn: parent
                    text: "Borrar todo"
                    color: Theme.isDark ? Theme.accentCyan : Theme.accentSolid
                    font.weight: Font.Medium
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: notifs.sweepAll() }
            }
        }

        // sin notificaciones: tarjeta de vidrio con campana, en vez de texto suelto sobre el fondo
        GlassPanel {
            visible: Notifs.count === 0 && notifHead.fits
            anchors { top: card.bottom; topMargin: Theme.space3 }
            width: parent.width; height: 72
            implicitWidth: 0; implicitHeight: 0
            radius: Theme.radiusLg
            tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
            borderColor: Theme.panelBorder
            veil: Prefs.blurIslands
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: Theme.space4
                spacing: Theme.space3
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "bell"; size: 22; color: Theme.textSecondary }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Txt { text: "Todo al día"; font.weight: Font.DemiBold; width: implicitWidth }
                    Txt { text: "Las notificaciones nuevas aparecerán aquí"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; width: implicitWidth }
                }
            }
        }

        // si quedan avisos fuera de la vista, una píldora dice cuántos y baja hasta ellos
        Rectangle {
            id: moreNotifs
            z: 5
            readonly property int hidden: {
                if (Notifs.count === 0 || notifs.height <= 0 || notifs.contentHeight <= notifs.height + 2 || notifs.atYEnd) return 0
                const per = notifs.count > 0 ? notifs.contentHeight / notifs.count : 1
                return Math.max(0, Math.round((notifs.contentHeight - notifs.contentY - notifs.height) / per))
            }
            visible: Notifs.count > 0 && opacity > 0
            opacity: hidden > 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            anchors { horizontalCenter: notifs.horizontalCenter; bottom: notifs.bottom; bottomMargin: Theme.space1 }
            width: mnRow.implicitWidth + 20; height: 26; radius: 13
            color: Theme.accentPurple
            Row { id: mnRow; anchors.centerIn: parent; spacing: 4
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "+" + moreNotifs.hidden + (moreNotifs.hidden === 1 ? " aviso más" : " avisos más"); color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "go-down-symbolic"; size: 12 } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: notifs.positionViewAtEnd() }
        }
        ListView {
            id: notifs
            anchors { top: notifHead.bottom; topMargin: Theme.space3; bottom: parent.bottom }
            width: parent.width
            spacing: Theme.space3
            clip: true
            interactive: contentHeight > height
            // juntos por app aunque hayan llegado intercalados (manda el más nuevo de cada una); los urgentes, arriba
            readonly property var items: {
                const groups = new Map()
                for (const m of Notifs.list.slice().reverse()) { const k = keyOf(m); if (groups.has(k)) groups.get(k).push(m); else groups.set(k, [m]) }
                const g = Array.from(groups.values())
                const hot = x => x.some(m => Notifs.isUrgent(m))
                return [].concat(...g.filter(hot), ...g.filter(x => !hot(x)))
            }
            // «Limpiar todo»: se van una tras otra y después se cierran (solo las que había al hacer clic)
            signal sweep()
            property var going: []
            function sweepAll() { if (sweeper.running) return; going = items.slice(); sweep(); sweeper.start() }
            Timer { id: sweeper; interval: Prefs.calm ? 1 : Motion.fast + 40 * 5; onTriggered: { const l = notifs.going; notifs.going = []; for (const m of l) if (m) Notifs.dismiss(m) } }
            // con un arreglo suelto, cerrar un aviso volvía a crear todas las tarjetas
            model: ScriptModel { values: notifs.items }
            add: ListAdd {}
            displaced: ListMove {}
            // los avisos de la misma app se apilan: el primero adelante y los demás asomando detrás
            property string openApp: ""
            function keyOf(m) { return m ? (m.appName || m.summary || "") : "" }
            delegate: GlassPanel {
                id: n
                required property var modelData
                required property int index
                readonly property string gkey: notifs.keyOf(modelData)
                readonly property var all: notifs.items
                readonly property bool lead: index === 0 || notifs.keyOf(all[index - 1]) !== gkey
                readonly property int groupSize: { if (!lead) return 0; let k = 1; while (index + k < all.length && notifs.keyOf(all[index + k]) === gkey) k++; return k }
                readonly property bool folded: notifs.openApp !== gkey
                visible: lead || !folded
                // se va la tarjeta y después se cierra el aviso: al cerrarlo su contenido desaparece
                SequentialAnimation {
                    id: leave
                    ParallelAnimation {
                        NumberAnimation { target: n; property: "opacity"; to: 0; duration: Motion.fast; easing.type: Motion.fastEasing }
                        NumberAnimation { target: n; property: "scale"; to: 0.94; duration: Motion.fast; easing.type: Motion.fastEasing }
                    }
                    // con el grupo apilado se cierra entero: es una sola tarjeta a la vista
                    ScriptAction { script: { const l = n.lead && n.folded ? n.all.slice(n.index, n.index + n.groupSize) : [n.modelData]; for (const m of l) if (m) Notifs.dismiss(m) } }
                }
                Connections { target: notifs; function onSweep() { if (n.visible) gone.start() } }
                SequentialAnimation {
                    id: gone
                    PauseAnimation { duration: 40 * Math.max(0, Math.min(5, n.index)) }
                    ParallelAnimation {
                        NumberAnimation { target: n; property: "opacity"; to: 0; duration: Motion.fast; easing.type: Motion.fastEasing }
                        NumberAnimation { target: swipe; property: "dx"; to: 64; duration: Motion.fast; easing.type: Motion.fastEasing }
                    }
                }
                // arrastrar a la derecha la descarta, igual que el aviso flotante
                transform: Translate { x: swipe.dx }
                DragHandler {
                    id: swipe
                    property real dx: 0
                    target: null
                    xAxis.enabled: true; yAxis.enabled: false
                    onTranslationChanged: if (active) dx = Math.max(0, translation.x)
                    onActiveChanged: if (!active) { if (dx > n.width * 0.3) leave.start(); else back.start() }
                    NumberAnimation on dx { id: back; running: false; to: 0; duration: Motion.fast; easing.type: Easing.OutBack }
                }
                readonly property bool urgent: Notifs.isUrgent(modelData)
                // al desplegar el grupo las de atrás aparecen, y lo de abajo se corre en vez de saltar
                property bool ready: false
                Component.onCompleted: Qt.callLater(() => n.ready = true)
                onVisibleChanged: if (visible && ready && !lead) unfold.start()
                ParallelAnimation {
                    id: unfold
                    NumberAnimation { target: n; property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                    NumberAnimation { target: n; property: "scale"; from: 0.96; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                }
                Behavior on height { enabled: n.ready && !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                z: -index
                elevated: true
                blockInput: true
            // cristal ahumado como la barra y los widgets (el overlay tiene blur); más denso que ellos para leerse
            tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
            borderColor: n.urgent ? Qt.alpha(Theme.warning, 0.7) : Theme.panelBorder
            veil: Prefs.blurIslands
                radius: Theme.radiusLg
                width: notifs.width
                height: visible ? Math.max(72, nb.implicitHeight + Theme.space4 * 2) : -notifs.spacing
                // tarjetas que asoman detrás (al 95 % y 90 %): solo el borde de abajo, para que no se transparenten por dentro
                Repeater {
                    model: n.lead && n.folded ? Math.min(2, n.groupSize - 1) : 0
                    Item {
                        required property int index
                        z: -1 - index
                        y: n.height + index * 5
                        width: n.width * (0.95 - index * 0.05); height: 5
                        anchors.horizontalCenter: parent.horizontalCenter
                        clip: true
                        opacity: 0.9 - index * 0.3
                        Rectangle {
                            y: parent.height - height; width: parent.width; height: Theme.radiusLg * 2
                            radius: Theme.radiusLg
                            color: Theme.surfaceHighest
                            border.width: 1; border.color: Theme.smokeBorder
                        }
                    }
                }
                // «N más»: despliega o vuelve a apilar el grupo
                Rectangle {
                    visible: n.lead && n.groupSize > 1
                    z: 2
                    anchors { right: parent.right; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space2 }
                    width: gl.implicitWidth + 16; height: 22; radius: 11
                    color: Qt.alpha(Theme.accentPurple, 0.85)
                    Txt { id: gl; anchors.centerIn: parent; width: implicitWidth; text: n.folded ? (n.groupSize - 1) + " más" : "Juntar"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: notifs.openApp = n.folded ? n.gkey : "" }
                }
                // clic: la acción principal de la notificación (abrir el chat, el correo…)
                TapHandler { onTapped: { const d = Notifs.defaultAction(n.modelData); if (d) { d(); Overlays.close() } } }

                NotifBadge {
                    id: badge
                    x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                    icon: Notifs.iconOf(n.modelData); photo: n.modelData.image || ""
                }
                HoverHandler { id: nHover }
                Column {
                    id: nb
                    anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    spacing: 0
                    Row {
                        width: parent.width; height: 24      // fija: al salir los botones la tarjeta no salta
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - nx.width - nm.width - nt.width; text: n.modelData.summary; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Txt { id: nt; anchors.verticalCenter: parent.verticalCenter; visible: width > 0; width: nHover.hovered ? 0 : implicitWidth
                              text: (n.modelData.appName && n.modelData.appName !== "notify-send" && n.modelData.appName !== n.modelData.summary ? n.modelData.appName + " · " : "") + Notifs.ago(n.modelData) + (clock.tick ? "" : ""); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 } }
                        // silenciar la app que la mandó (aparece al pasar el mouse)
                        IslandButton { id: nm; width: nHover.hovered && n.modelData.appName ? 24 : 0; visible: width > 0; height: 24; padding: 5
                            onClicked: { Notifs.toggleMute(n.modelData.appName); Notifs.toast("«" + n.modelData.appName + "» silenciada", "Las notificaciones silenciadas se guardan aquí. Se configura en Personalizar › Notificaciones", "notifications-disabled-symbolic") }
                            Icon { themeName: "notifications-disabled-symbolic"; size: 12; color: Theme.textSecondary } }
                        IslandButton { id: nx; width: nHover.hovered ? 24 : 0; visible: width > 0; height: 24; padding: 5; onClicked: leave.start(); Icon { name: "close"; size: 12; color: Theme.textSecondary } }
                    }
                    Txt {
                        width: parent.width
                        visible: text !== ""
                        text: n.modelData.body
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        maximumLineCount: nHover.hovered ? 8 : 2   // completa al pasar el mouse
                        elide: Text.ElideRight
                        color: Theme.textSecondary
                        font.pixelSize: Theme.labelSize + 1
                    }
                    // botones de la notificación
                    Row {
                        spacing: Theme.space2
                        topPadding: Theme.space1
                        visible: Notifs.buttons(n.modelData).length > 0
                        Repeater {
                            model: Notifs.buttons(n.modelData)
                            GlassButton { required property var modelData; height: 30; text: modelData.t; onClicked: modelData.a() }
                        }
                    }
                }
            }
        }
    }
}
