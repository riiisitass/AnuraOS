import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Centro de control + notificaciones (Figma Frame 9). Se abre con la campana.
// Arriba: ajustes rápidos, brillo, volumen, reproductor, captura y grabación.
// Debajo, fuera de la tarjeta: las notificaciones como tarjetas sueltas.
OverlayWindow {
    id: win
    name: "control"

    readonly property int cardWidth: 520
    readonly property real cardX: width - cardWidth - Theme.barMargin
    readonly property bool recording: SystemStatus.recording
    // refresca «hace N min» mientras el panel está abierto
    QtObject { id: clock; property bool tick: false }
    Timer { interval: 30000; repeat: true; running: win.open; onTriggered: clock.tick = !clock.tick }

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
        property real dy: win.shown ? 0 : -12
        transform: Translate { y: stack.dy }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on dy { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.1 } }

        GlassPanel {
            id: card
            elevated: true
            blockInput: true
            // cristal ahumado como la barra y los widgets (el overlay tiene blur); más denso que ellos para leerse
            tint: Prefs.blurIslands ? Qt.alpha(Theme.glassSmoke, Math.min(1, Theme.glassSmoke.a + 0.06)) : Theme.glassElevated
            borderColor: Theme.smokeBorder
            veil: Prefs.blurIslands
            radius: Theme.radiusXl
            width: parent.width
            height: col.implicitHeight + Theme.space6 * 2

            Column {
                id: col
                x: Theme.space6; y: Theme.space6
                width: card.width - Theme.space6 * 2
                spacing: Theme.space3

                Item {
                    width: parent.width; height: ccTitle.implicitHeight
                    Txt {
                        id: ccTitle
                        width: parent.width - ccGear.width - Theme.space2
                        text: "Centro de control"
                        font.pixelSize: Theme.titleSize
                        font.weight: Font.DemiBold
                        bottomPadding: Theme.space2
                    }
                    // atajo a Personalizar, donde están el resto de los ajustes
                    Rectangle {
                        id: ccGear
                        anchors { right: parent.right; top: parent.top }
                        width: 36; height: 36; radius: 18
                        color: gearM.containsMouse ? Theme.pressTint : Theme.hoverTint
                        border.width: 1; border.color: Theme.innerBorder
                        Icon { anchors.centerIn: parent; themeName: "preferences-system-symbolic"; size: 16 }
                        MouseArea { id: gearM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { Overlays.close(); Overlays.app("personalizar", "resumen") } }
                    }
                }

                Grid {
                    width: parent.width
                    columns: 2
                    spacing: Theme.space3
                    readonly property real half: (width - spacing) / 2
                    QuickTile {
                        width: parent.half; text: "Wi-Fi"
                        themeIcon: "network-wireless-symbolic"
                        available: SystemStatus.hasWifi
                        checked: SystemStatus.hasWifi && SystemStatus.wifiEnabled
                        onClicked: SystemStatus.setWifi(!SystemStatus.wifiEnabled)
                    }
                    QuickTile {
                        width: parent.half; text: "Bluetooth"
                        themeIcon: "bluetooth-active-symbolic"
                        available: SystemStatus.btAvailable
                        checked: SystemStatus.btEnabled
                        onClicked: SystemStatus.setBluetooth(!SystemStatus.btEnabled)
                    }
                    QuickTile {
                        width: parent.half; text: "Modo Juego"
                        themeIcon: "input-gaming-symbolic"
                        checked: SystemStatus.gameMode
                        onClicked: SystemStatus.setGameMode(!SystemStatus.gameMode)
                    }
                    QuickTile {
                        width: parent.half; text: "Luz nocturna"
                        themeIcon: "night-light-symbolic"
                        checked: SystemStatus.nightLight
                        onClicked: SystemStatus.setNightLight(!SystemStatus.nightLight)
                    }
                    QuickTile {
                        width: parent.half; text: SystemStatus.micMuted ? "Micrófono apagado" : "Micrófono"
                        themeIcon: SystemStatus.micMuted ? "microphone-disabled-symbolic" : "audio-input-microphone-symbolic"
                        available: SystemStatus.hasMic
                        checked: SystemStatus.hasMic && !SystemStatus.micMuted
                        onClicked: SystemStatus.toggleMic()
                    }
                    QuickTile {
                        width: parent.half; text: Theme.isDark ? "Modo oscuro" : "Modo claro"
                        themeIcon: Theme.isDark ? "weather-clear-night-symbolic" : "weather-clear-symbolic"
                        checked: Theme.isDark
                        onClicked: Theme.isDark = !Theme.isDark
                    }
                    QuickTile {
                        width: parent.half; text: "Ahorro de energía"
                        themeIcon: "battery-level-30-symbolic"
                        available: SystemStatus.powerProfile !== ""
                        checked: SystemStatus.powerProfile === "power-saver"
                        onClicked: SystemStatus.setPowerProfile(SystemStatus.powerProfile === "power-saver" ? "balanced" : "power-saver")
                    }
                    QuickTile {
                        width: parent.half; text: "Cafeína"
                        themeIcon: "preferences-desktop-screensaver-symbolic"
                        checked: SystemStatus.caffeine
                        onClicked: SystemStatus.setCaffeine(!SystemStatus.caffeine)
                    }
                }
                QuickTile {
                    width: parent.width; text: "No molestar"
                    themeIcon: "notifications-disabled-symbolic"
                    checked: Notifs.doNotDisturb
                    onClicked: Notifs.doNotDisturb = !Notifs.doNotDisturb
                }

                // Brillo (solo con backlight) y volumen
                Repeater {
                    model: SystemStatus.hasBacklight ? ["brightness", "volume"] : ["volume"]
                    Rectangle {
                        id: sl
                        required property string modelData
                        readonly property bool isVol: modelData === "volume"
                        width: col.width
                        height: 60
                        radius: Theme.radiusMd
                        color: Theme.hoverTint
                        border.width: 1
                        border.color: Theme.innerBorder
                        Icon {
                            id: slIcon
                            x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                            size: 16
                            // el parlante dibuja las ondas según el nivel
                            themeName: sl.isVol ? (SystemStatus.muted || SystemStatus.volume <= 0.001 ? "audio-volume-muted-symbolic"
                                       : SystemStatus.volume < 0.34 ? "audio-volume-low-symbolic" : SystemStatus.volume < 0.67 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic")
                                       : "display-brightness-symbolic"
                            // clic en el parlante: silenciar o volver a oír
                            MouseArea { anchors.fill: parent; anchors.margins: -8; enabled: sl.isVol; cursorShape: Qt.PointingHandCursor; onClicked: SystemStatus.toggleMute() }
                        }
                        Column {
                            anchors { left: slIcon.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Txt {
                                width: parent.width
                                // con el porcentaje, y el nombre de la salida si hay más de una
                                text: (sl.isVol ? (SystemStatus.sinks.length > 1 ? "Volumen · " + SystemStatus.sinkName(SystemStatus.defaultSink) : "Volumen") : "Brillo")
                                      + "  ·  " + Math.round((sl.isVol ? (SystemStatus.muted ? 0 : SystemStatus.volume) : SystemStatus.brightness) * 100) + " %"
                                elide: Text.ElideRight
                                font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                            }
                            QSlider {
                                width: parent.width
                                value: sl.isVol ? (SystemStatus.muted ? 0 : SystemStatus.volume) : SystemStatus.brightness
                                onMoved: v => sl.isVol ? SystemStatus.setVolume(v) : SystemStatus.setBrightness(v)
                            }
                        }
                    }
                }

                MediaCard { width: parent.width }

                Row {
                    width: parent.width
                    spacing: Theme.space3
                    readonly property real half: (width - spacing) / 2
                    GlassButton {
                        width: parent.half; height: 48; radius: Theme.radiusMd
                        themeIcon: "camera-photo-symbolic"
                        text: "Captura de pantalla"
                        onClicked: win.shot()
                    }
                    GlassButton {
                        width: parent.half; height: 48; radius: Theme.radiusMd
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

        // ── Notificaciones ──
        Item {
            id: notifHead
            anchors.top: card.bottom
            anchors.topMargin: Theme.space4
            width: parent.width
            height: 24
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - clearBtn.width
                text: Notifs.count > 0 ? "Notificaciones · " + Notifs.count : "Notificaciones"
                font.weight: Font.DemiBold
                color: Notifs.count > 0 ? Theme.textPrimary : Theme.textSecondary
            }
            Txt {
                id: clearBtn
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: implicitWidth
                visible: Notifs.count > 0
                text: "Limpiar todo"
                color: Theme.accentPurple
                font.weight: Font.Medium
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.clearAll() }
            }
        }

        // sin notificaciones: tarjeta de vidrio con campana, en vez de texto suelto sobre el fondo
        GlassPanel {
            visible: Notifs.count === 0
            anchors { top: notifHead.bottom; topMargin: Theme.space3 }
            width: parent.width; height: 72
            implicitWidth: 0; implicitHeight: 0
            radius: Theme.radiusLg
            tint: Prefs.blurIslands ? Theme.glassSmoke : Theme.glassElevated
            borderColor: Theme.smokeBorder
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
            model: Notifs.list.slice().reverse()
            // avisos seguidos de la misma app se apilan: el primero adelante y los demás asomando detrás
            property string openApp: ""
            function keyOf(m) { return m ? (m.appName || m.summary || "") : "" }
            delegate: GlassPanel {
                id: n
                required property var modelData
                required property int index
                readonly property string gkey: notifs.keyOf(modelData)
                readonly property var all: notifs.model
                readonly property bool lead: index === 0 || notifs.keyOf(all[index - 1]) !== gkey
                readonly property int groupSize: { if (!lead) return 0; let k = 1; while (index + k < all.length && notifs.keyOf(all[index + k]) === gkey) k++; return k }
                readonly property bool folded: notifs.openApp !== gkey
                visible: lead || !folded
                z: -index
                elevated: true
                blockInput: true
            // cristal ahumado como la barra y los widgets (el overlay tiene blur); más denso que ellos para leerse
            tint: Prefs.blurIslands ? Qt.alpha(Theme.glassSmoke, Math.min(1, Theme.glassSmoke.a + 0.06)) : Theme.glassElevated
            borderColor: Theme.smokeBorder
            veil: Prefs.blurIslands
                radius: Theme.radiusLg
                width: notifs.width
                height: visible ? Math.max(72, nb.implicitHeight + Theme.space4 * 2) : -notifs.spacing
                // tarjetas que asoman detrás (al 95 % y 90 %)
                Repeater {
                    model: n.lead && n.folded ? Math.min(2, n.groupSize - 1) : 0
                    Rectangle {
                        required property int index
                        z: -1 - index
                        width: n.width * (0.95 - index * 0.05); height: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: n.height - 10 + index * 5
                        radius: Theme.radiusLg
                        color: Theme.glassElevated
                        border.width: 1; border.color: Theme.smokeBorder
                        opacity: 0.8 - index * 0.25
                    }
                }
                // «+N»: despliega o vuelve a apilar el grupo
                Rectangle {
                    visible: n.lead && n.groupSize > 1
                    z: 2
                    anchors { right: parent.right; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space2 }
                    width: gl.implicitWidth + 16; height: 22; radius: 11
                    color: Qt.alpha(Theme.accentPurple, 0.85)
                    Txt { id: gl; anchors.centerIn: parent; width: implicitWidth; text: n.folded ? "+" + (n.groupSize - 1) : "Apilar"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: notifs.openApp = n.folded ? n.gkey : "" }
                }
                // clic: la acción principal de la notificación (abrir el chat, el correo…)
                TapHandler { onTapped: { const d = Notifs.defaultAction(n.modelData); if (d) { d(); Overlays.close() } } }

                Rectangle {
                    id: badge
                    x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: 11
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentPurple }
                        GradientStop { position: 1.0; color: Theme.accentCyan }
                    }
                    Icon { anchors.centerIn: parent; size: 20; color: "white"; themeName: n.modelData.appIcon || "preferences-system-notifications-symbolic" }
                }
                HoverHandler { id: nHover }
                Column {
                    id: nb
                    anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Row {
                        width: parent.width
                        Txt { width: parent.width - nx.width - nm.width; text: n.modelData.summary; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        // silenciar la app que la mandó (aparece al pasar el mouse)
                        IslandButton { id: nm; width: nHover.hovered && n.modelData.appName ? 24 : 0; visible: width > 0; height: 24; padding: 5
                            onClicked: { Notifs.toggleMute(n.modelData.appName); Notifs.toast("«" + n.modelData.appName + "» silenciada", "Sus avisos esperan aquí. Se reactiva en Personalizar › Notificaciones", "notifications-disabled-symbolic") }
                            Icon { themeName: "notifications-disabled-symbolic"; size: 12; color: Theme.textSecondary } }
                        IslandButton { id: nx; width: 24; height: 24; padding: 5; onClicked: Notifs.dismiss(n.modelData); Icon { name: "close"; size: 12; color: Theme.textSecondary } }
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
                    // app y hace cuánto
                    Txt {
                        width: parent.width
                        text: [n.modelData.appName, Notifs.ago(n.modelData) + (clock.tick ? "" : "")].filter(x => x).join(" · ")
                        color: Theme.textSecondary; opacity: 0.75
                        font.pixelSize: Theme.labelSize - 1
                        elide: Text.ElideRight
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
