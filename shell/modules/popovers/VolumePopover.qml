import QtQuick
import Quickshell
import Quickshell.Io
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
    // una app que suena es un flujo «Stream/Output/Audio» (Quickshell lo marca isSink: no sirve para filtrar)
    readonly property var apps: nodes.filter(n => n.isStream && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    readonly property var rows: [outputs, inputs, apps][tab]

    // n.audio solo existe en nodos enlazados: se siguen todos mientras el panel está abierto
    // (seguir solo los que ya tenían audio dejaba fuera a cada app nueva)
    PwObjectTracker { objects: pop.open ? Pipewire.nodes.values : [] }

    // empieza en «Apps» si algo suena; el panel se crea al abrirse y los flujos llegan un instante
    // después, así que también cambia cuando aparecen (salvo que ya hayas elegido otra pestaña)
    property bool picked: false
    onOpenChanged: if (open) { picked = false; tab = apps.length ? 2 : 0; refreshRoutes() }

    // ── Salida por app: por qué parlante o audífono suena cada una (pipewire-pulse) ──
    // routes: id del nodo de PipeWire → { input: índice de pactl, sink: nombre de la salida }
    property var routes: ({})
    readonly property bool canRoute: outputs.length > 1
    function refreshRoutes() { if (open && canRoute && !routeProc.running) routeProc.running = true }
    onAppsChanged: { if (open && !picked && tab === 0 && apps.length) tab = 2; refreshRoutes() }
    onTabChanged: refreshRoutes()
    Process {
        id: routeProc
        command: ["sh", "-c", "pactl -f json list sink-inputs; echo; echo ---; pactl -f json list sinks"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parts = text.split("\n---\n"), ins = JSON.parse(parts[0]), sinks = JSON.parse(parts[1])
                    const byIdx = {}
                    sinks.forEach(k => byIdx[k.index] = k.name)
                    const r = {}
                    ins.forEach(i => { const id = (i.properties || {})["object.id"]; if (id) r[id] = { input: i.index, sink: byIdx[i.sink] || "" } })
                    pop.routes = r
                } catch (e) { pop.routes = ({}) }
            }
        }
    }
    function routeOf(n) { return routes[String(n.id)] }
    function outputName(sink) {
        const o = outputs.find(x => x.name === sink)
        return o ? label(o).replace(/^(Audio interno|Built-in Audio)\s*/i, "").replace(/\s+(Analog|Digital) Stereo.*$/i, "") || label(o) : "…"
    }
    // la app pasa a la salida siguiente
    function cycleOutput(n) {
        const r = routeOf(n)
        if (!r || outputs.length < 2) return
        const i = outputs.findIndex(x => x.name === r.sink), next = outputs[(i + 1) % outputs.length]
        // execDetached: un Process reutilizado con otro comando a veces no volvía a arrancar
        Quickshell.execDetached(["pactl", "move-sink-input", String(r.input), next.name])
        // se ve al instante; no se vuelve a leer enseguida: pactl tarda en reflejar el cambio y
        // una lectura temprana devolvía la salida anterior (el siguiente clic no hacía nada)
        const nr = Object.assign({}, routes); nr[String(n.id)] = { input: r.input, sink: next.name }; routes = nr
    }

    function label(n) {
        const p = n.properties || {}
        // sin tarjeta de sonido PipeWire inventa una salida que no suena
        if (n.name === "auto_null") return "Sin salida de audio"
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
            property real drawn: v
            // al silenciar o cambiar de golpe el anillo se vacía o llena; arrastrando sigue al puntero
            Behavior on drawn { enabled: pop.shown && !dialArea.turning && !Prefs.lightMode; NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }

            Canvas {
                id: ring
                anchors.fill: parent
                property real v: dial.drawn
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
                    ctx.strokeStyle = Theme.accentPurple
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
                id: dialArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                // clic: silenciar; arrastrar por el anillo: girarlo como una perilla
                property bool turning: false
                property point from: Qt.point(0, 0)
                onPressed: m => { turning = false; from = Qt.point(m.x, m.y) }
                function angle(x, y) { return Math.atan2(x - width / 2, height / 2 - y) / (Math.PI * 2) }
                property real last: 0
                property real turned: 0
                onPositionChanged: m => {
                    if (!turning && Math.hypot(m.x - from.x, m.y - from.y) < 6) return
                    // cuenta cuánto se giró desde donde se agarró: no salta al ángulo del puntero ni de 100 a 0
                    if (!turning) { turning = true; last = angle(from.x, from.y); turned = SystemStatus.muted ? 0 : SystemStatus.volume; if (SystemStatus.muted) SystemStatus.toggleMute() }
                    const a = angle(m.x, m.y)
                    let d = a - last
                    if (d > 0.5) d -= 1; else if (d < -0.5) d += 1
                    last = a
                    turned = Math.max(0, Math.min(1, turned + d))
                    SystemStatus.setVolume(turned)
                }
                onReleased: { if (!turning) SystemStatus.toggleMute(); turning = false }
                onCanceled: turning = false
                StepWheel { onStep: dir => SystemStatus.setVolume(Math.max(0, Math.min(1, SystemStatus.volume + dir * 0.05))) }
            }
        }
    }

    SegTabs {
        width: parent.width
        model: ["Salidas", "Entradas", "Apps"]
        current: pop.tab
        onPicked: i => { pop.picked = true; pop.tab = i }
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
            height: pop.tab === 2 && pop.canRoute && pop.routeOf(modelData) ? 80 : 60
            radius: Theme.radiusMd
            color: row.isDefault ? Theme.tonalContainer : Theme.hoverTint
            border.width: 1
            border.color: "transparent"
            readonly property bool choosable: pop.tab < 2 && !row.isDefault
            readonly property color ink: row.isDefault ? Theme.inkOnTonal : Theme.textPrimary
            function choose() {
                if (pop.tab === 0) Pipewire.preferredDefaultAudioSink = row.modelData
                else if (pop.tab === 1) Pipewire.preferredDefaultAudioSource = row.modelData
            }
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            // toda la fila la elige, no solo el nombre (el deslizador y el silencio van encima)
            MouseArea { anchors.fill: parent; enabled: row.choosable; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: row.choose() }

            Icon {
                id: ri
                x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                themeName: pop.iconFor(row.modelData)
                size: 18
            }
            Column {
                anchors { left: ri.right; leftMargin: Theme.space3; right: mute.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                spacing: 2
                Item {
                    width: parent.width; height: name.implicitHeight
                    Txt {
                        id: name
                        width: Math.min(implicitWidth, parent.width - pct.width - (used.visible ? 20 : 0) - Theme.space2)
                        text: pop.label(row.modelData); color: row.ink
                        font.weight: Font.Medium; elide: Text.ElideRight
                    }
                    Icon { id: used; visible: row.isDefault && pop.rows.length > 1; anchors { left: name.right; leftMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                           themeName: "object-select-symbolic"; size: 14; tinted: true; color: Theme.inkOnTonal }
                    Txt {
                        id: pct
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: implicitWidth
                        text: row.modelData.audio.muted ? "Silencio" : Math.round(row.modelData.audio.volume * 100) + "%"
                        color: row.isDefault ? Theme.inkOnTonal : Theme.textSecondary
                        font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                    }
                }
                // por dónde suena la app (con dos o más salidas): clic la pasa a la siguiente
                Rectangle {
                    readonly property var route: pop.tab === 2 && pop.canRoute ? pop.routeOf(row.modelData) : undefined
                    visible: !!route
                    width: Math.min(parent.width, outRow.implicitWidth + Theme.space2 * 2); height: visible ? 20 : 0
                    radius: 10
                    color: outArea.containsMouse ? Theme.tonalContainer : Qt.alpha(Theme.accentPurple, 0.12)
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Row {
                        id: outRow
                        anchors.centerIn: parent; spacing: 4
                        Icon { anchors.verticalCenter: parent.verticalCenter; size: 11; color: Theme.textSecondary
                               themeName: /head|auric/i.test(parent.parent.route ? pop.outputName(parent.parent.route.sink) : "") ? "audio-headphones-symbolic" : "audio-speakers-symbolic" }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 220)
                              text: parent.parent.route ? pop.outputName(parent.parent.route.sink) : ""
                              color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                        Icon { anchors.verticalCenter: parent.verticalCenter; size: 10; color: Theme.textSecondary; themeName: "media-playlist-repeat-symbolic" }
                    }
                    MouseArea { id: outArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pop.cycleOutput(row.modelData) }
                }
                QSlider {
                    width: parent.width
                    implicitHeight: 20
                    label: "Volumen de " + pop.label(row.modelData)
                    value: row.modelData.audio.muted ? 0 : row.modelData.audio.volume
                    onMoved: v => { row.modelData.audio.muted = false; row.modelData.audio.volume = v }
                }
            }
            IslandButton {
                id: mute
                label: (row.modelData.audio.muted ? "Activar " : "Silenciar ") + pop.label(row.modelData)
                anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                onClicked: row.modelData.audio.muted = !row.modelData.audio.muted
                Icon {
                    size: 14
                    themeName: row.modelData.audio.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                    tinted: true; color: row.modelData.audio.muted ? Theme.error : row.isDefault ? Theme.inkOnTonal : Theme.textSecondary
                }
            }
        }
    }

    // ── Entradas: filtro de ruido del micrófono (PipeWire con WebRTC) ──
    Rectangle {
        visible: pop.tab === 1
        width: parent.width; height: visible ? 56 : 0
        radius: Theme.radiusMd
        color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
        Icon { id: nsIcon; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "audio-input-microphone-symbolic"; size: 16 }
        Column {
            anchors { left: nsIcon.right; leftMargin: Theme.space3; right: nsSwitch.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: "Micrófono sin ruido"; font.weight: Font.Medium }
            Txt { width: parent.width; text: "Quita ventilador y teclado en llamadas"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        }
        Switch {
            id: nsSwitch; label: "Micrófono sin ruido"
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            checked: SystemStatus.noiseSuppress
            onToggled: on => SystemStatus.setNoiseSuppress(on)
        }
    }
}
