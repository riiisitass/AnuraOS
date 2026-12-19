import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../theme"
import "../../components"
import "../../services"

// Mezclador de audio (Figma Frame 32): anillo con el volumen general
// (rueda para cambiarlo, clic para silenciar) y pestañas
// Salidas / Entradas / Apps, cada fila con su deslizador y su silencio.
PopoverCard {
    id: pop
    name: "volume"
    title: "Mezclador de audio"
    cardWidth: 360

    property int tab: 2
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream && (n.properties["media.class"] || "").startsWith("Audio/Source"))
    readonly property var apps: nodes.filter(n => n.isStream && !n.isSink && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    readonly property var rows: [outputs, inputs, apps][tab]

    PwObjectTracker { objects: pop.open ? pop.nodes : [] }

    onOpenChanged: if (open) tab = apps.length ? 2 : 0

    function label(n) {
        const p = n.properties || {}
        return p["application.name"] || n.description || n.nickname || n.name
    }
    function iconFor(n) {
        if (tab === 0) return /head|auric/i.test(label(n)) ? "audio-headphones-symbolic" : "audio-speakers-symbolic"
        if (tab === 1) return "audio-input-microphone-symbolic"
        const p = n.properties || {}
        return p["application.icon-name"] || (p["application.process.binary"] || "").toLowerCase() || "applications-multimedia"
    }

    // ── Anillo de volumen ──
    Item {
        width: parent.width
        height: 150
        Item {
            id: dial
            anchors.centerIn: parent
            width: 136; height: 136
            readonly property real v: SystemStatus.muted ? 0 : SystemStatus.volume

            Canvas {
                id: ring
                anchors.fill: parent
                property real v: dial.v
                onVChanged: requestPaint()
                Connections { target: Theme; function onIsDarkChanged() { ring.requestPaint() } }
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const r = width / 2 - 7, c = width / 2
                    ctx.lineWidth = 10
                    ctx.lineCap = "round"
                    ctx.strokeStyle = Theme.hoverTint
                    ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
                    if (v <= 0) return
                    const g = ctx.createLinearGradient(0, 0, width, height)
                    g.addColorStop(0, Theme.accentPurple)
                    g.addColorStop(1, Theme.accentCyan)
                    ctx.strokeStyle = g
                    ctx.beginPath()
                    ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, v))
                    ctx.stroke()
                }
            }
            Column {
                anchors.centerIn: parent
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: implicitWidth
                    text: SystemStatus.muted ? "—" : Math.round(SystemStatus.volume * 100) + "%"
                    font.pixelSize: Theme.titleSize + 8
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: implicitWidth
                    text: SystemStatus.muted ? "Silenciado" : "Volumen"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.labelSize
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemStatus.toggleMute()
                onWheel: w => SystemStatus.setVolume(SystemStatus.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            }
        }
    }

    // ── Pestañas ──
    Rectangle {
        width: parent.width
        height: 36
        radius: Theme.radiusXs + 2
        color: Theme.hoverTint
        border.width: 1; border.color: Theme.borderSpecular
        Row {
            anchors.fill: parent
            anchors.margins: 3
            Repeater {
                model: ["Salidas", "Entradas", "Apps"]
                Rectangle {
                    id: seg
                    required property string modelData
                    required property int index
                    width: parent.width / 3
                    height: parent.height
                    radius: Theme.radiusXs
                    color: pop.tab === index ? Theme.accentPurple : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Txt {
                        anchors.centerIn: parent; width: implicitWidth
                        text: seg.modelData
                        font.weight: Font.Medium
                        font.pixelSize: Theme.labelSize + 1
                        color: pop.tab === seg.index ? "white" : Theme.textSecondary
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pop.tab = seg.index }
                }
            }
        }
    }

    // estado vacío con ícono y una pista de qué aparecerá aquí
    Column {
        width: parent.width
        visible: pop.rows.length === 0
        topPadding: Theme.space3; bottomPadding: Theme.space2
        spacing: Theme.space1
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            themeName: ["audio-speakers-symbolic", "audio-input-microphone-symbolic", "applications-multimedia-symbolic"][pop.tab]
            size: 24; opacity: 0.55
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            font.weight: Font.Medium
            text: ["No hay salidas de audio", "No hay micrófonos", "Ninguna app está sonando"][pop.tab]
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize
            text: ["Conecta parlantes o audífonos", "Conecta un micrófono", "Cuando una app reproduzca sonido, ajústala aquí"][pop.tab]
        }
    }

    Repeater {
        model: pop.rows
        Rectangle {
            id: row
            required property var modelData
            readonly property bool isDefault: pop.tab === 0 ? modelData === Pipewire.defaultAudioSink
                                              : pop.tab === 1 ? modelData === Pipewire.defaultAudioSource : false
            width: pop.cardWidth - Theme.space4 * 2
            height: 60
            radius: Theme.radiusMd
            color: row.isDefault ? Qt.alpha(Theme.accentPurple, 0.14) : Theme.hoverTint
            border.width: 1
            border.color: row.isDefault ? Qt.alpha(Theme.accentPurple, 0.45) : Theme.borderSpecular

            Icon {
                id: ri
                x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                themeName: pop.iconFor(row.modelData)
                size: 18
            }
            Column {
                anchors { left: ri.right; leftMargin: Theme.space3; right: mute.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                spacing: 2
                Txt {
                    width: parent.width
                    text: pop.label(row.modelData)
                    font.weight: Font.Medium
                    MouseArea {
                        anchors.fill: parent
                        enabled: pop.tab < 2 && !row.isDefault
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: pop.tab === 0 ? (Pipewire.preferredDefaultAudioSink = row.modelData)
                                                 : (Pipewire.preferredDefaultAudioSource = row.modelData)
                    }
                }
                QSlider {
                    width: parent.width
                    implicitHeight: 20
                    value: row.modelData.audio.muted ? 0 : row.modelData.audio.volume
                    onMoved: v => { row.modelData.audio.muted = false; row.modelData.audio.volume = v }
                }
            }
            IslandButton {
                id: mute
                anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                onClicked: row.modelData.audio.muted = !row.modelData.audio.muted
                Icon {
                    size: 14
                    themeName: row.modelData.audio.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                    color: row.modelData.audio.muted ? Theme.error : Theme.textSecondary
                }
            }
        }
    }

    // ── Entradas: filtro de ruido del micrófono (PipeWire con WebRTC) ──
    Rectangle {
        visible: pop.tab === 1
        width: parent.width; height: visible ? 56 : 0
        radius: Theme.radiusMd
        color: Theme.hoverTint; border.width: 1; border.color: Theme.innerBorder
        Icon { id: nsIcon; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "audio-input-microphone-symbolic"; size: 16 }
        Column {
            anchors { left: nsIcon.right; leftMargin: Theme.space3; right: nsSwitch.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: "Micrófono sin ruido"; font.weight: Font.Medium }
            Txt { width: parent.width; text: "Quita ventilador, teclado y eco en llamadas"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        }
        Switch {
            id: nsSwitch
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            checked: SystemStatus.noiseSuppress
            onToggled: on => SystemStatus.setNoiseSuppress(on)
        }
    }
}
