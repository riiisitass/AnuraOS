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
    property bool recording: false

    function shot() {
        Overlays.close()
        Quickshell.execDetached(["sh", "-c", "sleep 0.3; command -v ranitax-screenshot >/dev/null && exec ranitax-screenshot zona || exec sh -c 'grim -g \"$(slurp)\" - | wl-copy'"])
    }
    function toggleRecord() {
        if (recording) {
            Quickshell.execDetached(["pkill", "-INT", "-x", "wf-recorder"])
            Notifs.toast("Grabación guardada", "En ~/Videos", "media-record-symbolic")
        } else {
            Overlays.close()
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/Videos"; exec wf-recorder -f "$HOME/Videos/grabacion-$(date +%Y%m%d-%H%M%S).mp4"'])
        }
        recording = !recording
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
        Behavior on dy { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }

        GlassPanel {
            id: card
            elevated: true
            blockInput: true
            radius: Theme.radiusLg
            width: parent.width
            height: col.implicitHeight + Theme.space6 * 2

            Column {
                id: col
                x: Theme.space6; y: Theme.space6
                width: card.width - Theme.space6 * 2
                spacing: Theme.space3

                Txt {
                    width: parent.width
                    text: "Centro de control"
                    font.pixelSize: Theme.titleSize
                    font.weight: Font.DemiBold
                    bottomPadding: Theme.space2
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
                        themeIcon: "weather-clear-night-symbolic"
                        checked: SystemStatus.nightLight
                        onClicked: SystemStatus.setNightLight(!SystemStatus.nightLight)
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
                        border.color: Theme.borderSpecular
                        Icon {
                            id: slIcon
                            x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                            size: 16
                            themeName: sl.isVol ? (SystemStatus.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic") : "display-brightness-symbolic"
                        }
                        Column {
                            anchors { left: slIcon.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Txt { width: parent.width; text: sl.isVol ? "Volumen" : "Brillo"; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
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
                text: Notifs.count > 0 ? "Notificaciones" : "Sin notificaciones nuevas"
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

        ListView {
            id: notifs
            anchors { top: notifHead.bottom; topMargin: Theme.space3; bottom: parent.bottom }
            width: parent.width
            spacing: Theme.space3
            clip: true
            interactive: contentHeight > height
            model: Notifs.list.slice().reverse()
            delegate: GlassPanel {
                id: n
                required property var modelData
                elevated: true
                blockInput: true
                radius: Theme.radiusLg
                width: notifs.width
                height: Math.max(72, nb.implicitHeight + Theme.space4 * 2)

                Rectangle {
                    id: badge
                    x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: 11
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentPurple }
                        GradientStop { position: 1.0; color: Qt.lighter(Theme.accentPurple, 1.2) }
                    }
                    Icon { anchors.centerIn: parent; size: 20; color: "white"; themeName: n.modelData.appIcon || "preferences-system-notifications-symbolic" }
                }
                Column {
                    id: nb
                    anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Row {
                        width: parent.width
                        Txt { width: parent.width - nx.width; text: n.modelData.summary; font.weight: Font.DemiBold }
                        IslandButton { id: nx; width: 24; height: 24; padding: 5; onClicked: Notifs.dismiss(n.modelData); Icon { name: "close"; size: 12; color: Theme.textSecondary } }
                    }
                    Txt {
                        width: parent.width
                        visible: text !== ""
                        text: n.modelData.body
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        color: Theme.textSecondary
                        font.pixelSize: Theme.labelSize + 1
                    }
                }
            }
        }
    }
}
