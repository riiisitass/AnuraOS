import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Sonido, todo a la vista y sin pestañas: el volumen general en grande, por dónde suena,
// cada app con su volumen y el micrófono con su nivel en vivo.
PopoverCard {
    id: pop
    name: "volume"
    title: "Sonido"
    cardWidth: 380
    actionText: "Más ajustes"
    onAction: Overlays.app("personalizar", "sonidos")

    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream && (n.properties["media.class"] || "").startsWith("Audio/Source"))
    // una app que suena es un flujo «Stream/Output/Audio» (Quickshell lo marca isSink: no sirve para filtrar)
    readonly property var apps: nodes.filter(n => n.isStream && (n.properties["media.class"] || "") === "Stream/Output/Audio")
    readonly property bool noOutput: outputs.every(n => n.name === "auto_null")

    // n.audio solo existe en nodos enlazados: se siguen todos mientras el panel está abierto
    // (seguir solo los que ya tenían audio dejaba fuera a cada app nueva)
    PwObjectTracker { objects: pop.open ? Pipewire.nodes.values : [] }
    onOpenChanged: if (open) { choosing = ""; refreshRoutes() }

    // ── Salida por app: por qué parlante o audífono suena cada una (pipewire-pulse) ──
    // routes: id del nodo de PipeWire → { input: índice de pactl, sink: nombre de la salida }
    property var routes: ({})
    readonly property bool canRoute: outputs.length > 1
    function refreshRoutes() { if (open && canRoute && !routeProc.running) routeProc.running = true }
    onAppsChanged: refreshRoutes()
    onCanRouteChanged: refreshRoutes()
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
    // la app pasa a sonar por esa salida
    property string choosing: ""         // id de la app que está eligiendo salida
    function sendTo(n, out) {
        const r = routeOf(n)
        choosing = ""
        if (!r || r.sink === out.name) return
        // execDetached: un Process reutilizado con otro comando a veces no volvía a arrancar
        Quickshell.execDetached(["pactl", "move-sink-input", String(r.input), out.name])
        // se ve al instante; no se vuelve a leer enseguida: pactl tarda en reflejar el cambio
        const nr = Object.assign({}, routes); nr[String(n.id)] = { input: r.input, sink: out.name }; routes = nr
    }

    function label(n) {
        const p = n.properties || {}
        // sin tarjeta de sonido PipeWire inventa una salida que no suena
        if (n.name === "auto_null") return "Sin salida de audio"
        return p["application.name"] || n.description || n.nickname || n.name
    }
    // «Audio interno Estéreo analógico» no le dice nada a nadie; con dos iguales se deja el nombre completo
    function plain(n) {
        const d = label(n), k = d + " " + n.name
        return /hdmi|displayport/i.test(k) ? "Pantalla (HDMI)" : /^(Audio interno|Built-in Audio)/i.test(d) ? (n.isSink ? "Parlantes del equipo" : "Micrófono del equipo") : d
    }
    function nice(n) {
        const t = plain(n), same = (n.isSink ? outputs : inputs).filter(x => plain(x) === t).length
        return same > 1 ? label(n) : t
    }
    // qué suena en la app: el título del video o la canción, si lo dice
    function playing(n) {
        const m = (n.properties || {})["media.name"] || ""
        return m === label(n) || /^(playback|audio ?stream|audio-?src|pw-play|pw-cat|stream)/i.test(m) ? "" : m
    }
    function outIcon(n) { return /head|auric|bluez/i.test(label(n) + n.name) ? "audio-headphones-symbolic" : /hdmi|displayport/i.test(label(n) + n.name) ? "video-display-symbolic" : "audio-speakers-symbolic" }
    function appIcon(n) {
        const p = n.properties || {}
        for (const k of [p["application.icon-name"], (p["application.process.binary"] || "").toLowerCase()]) if (k && Quickshell.iconPath(k, true)) return k
        return "applications-multimedia"
    }
    function pct(a) { return a.muted ? "Silencio" : Math.round(a.volume * 100) + "%" }

    component Head: Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold; topPadding: Theme.space1 }

    // nivel en vivo: sube al instante y baja suave
    component Meter: Rectangle {
        id: mt
        property var source: null
        property bool on: true
        property real peak: 0
        height: 4; radius: 2; color: Theme.hoverTint
        PwNodePeakMonitor { node: mt.source; enabled: pop.open && mt.on && !!mt.source
                            onPeakChanged: mt.peak = Math.max(peak, mt.peak * 0.86) }
        // sin señal el medidor no avisa: se vacía solo
        Timer { running: pop.open && mt.peak > 0; interval: 90; repeat: true; onTriggered: mt.peak = mt.peak < 0.01 ? 0 : mt.peak * 0.8 }
        Rectangle { height: parent.height; radius: 2; width: parent.width * Math.min(1, Math.sqrt(mt.peak)); visible: width > 1
                    color: mt.peak > 0.9 ? Theme.warning : Theme.success }
    }
    // una salida o un micrófono para elegir
    component Choice: Rectangle {
        id: ch
        property string text
        property string icon
        property bool on: false
        signal picked()
        width: parent.width; height: 40; radius: Theme.radiusSm
        color: on ? Theme.tonalContainer : chArea.containsMouse ? Theme.hoverTint : "transparent"
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Icon { id: chIc; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 16; tinted: true; themeName: ch.icon; color: ch.on ? Theme.inkOnTonal : Theme.textSecondary }
        Txt { anchors { left: chIc.right; leftMargin: Theme.space3; right: chOk.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
              text: ch.text; elide: Text.ElideRight; font.weight: ch.on ? Font.DemiBold : Font.Normal; color: ch.on ? Theme.inkOnTonal : Theme.textPrimary }
        Icon { id: chOk; visible: ch.on; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } size: 14; tinted: true; themeName: "object-select-symbolic"; color: Theme.inkOnTonal }
        MouseArea { id: chArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
        KeyArea { gap: 0; radius: ch.radius; name: ch.text + (ch.on ? ", en uso" : ""); onActivated: ch.picked() }
    }

    // ── Volumen general: una barra grande que se arrastra; el parlante silencia ──
    Rectangle {
        id: big
        readonly property real v: SystemStatus.muted ? 0 : Math.min(1, SystemStatus.volume)
        property real drawn: v
        Behavior on drawn { enabled: pop.shown && !bigArea.pressed && !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        visible: !pop.noOutput      // sin nada que suene, la barra solo decía «Silenciado»
        width: parent.width; height: 56; radius: 18
        color: Theme.surfaceHigh
        activeFocusOnTab: true
        readonly property bool keyArea: true
        Accessible.role: Accessible.Slider; Accessible.name: "Volumen general"
        readonly property int minimumValue: 0
        readonly property int maximumValue: 1
        readonly property real value: v
        function nudge(d) { SystemStatus.setVolume(SystemStatus.volume + d) }
        Keys.onRightPressed: nudge(0.05)
        Keys.onLeftPressed: nudge(-0.05)
        ClippingRectangle {
            anchors.fill: parent; radius: big.radius; color: "transparent"
            Rectangle { height: big.height; width: big.width * big.drawn; color: Theme.accentSolid }
        }
        Rectangle { anchors { fill: parent; margins: -3 } radius: big.radius + 3; color: "transparent"; border.width: 2; border.color: Qt.alpha(Theme.accentSolid, 0.8); visible: big.activeFocus }
        MouseArea {
            id: bigArea
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function put(x) { SystemStatus.setVolume(x / width) }
            onPressed: m => put(m.x)
            onPositionChanged: m => { if (pressed) put(m.x) }
            StepWheel { onStep: dir => big.nudge(dir * 0.05) }
        }
        IslandButton {
            x: Theme.space2; anchors.verticalCenter: parent.verticalCenter
            label: SystemStatus.muted ? "Activar el sonido" : "Silenciar todo"
            onClicked: SystemStatus.toggleMute()
            Icon { size: 20; tinted: true; themeName: SystemStatus.muted || big.v === 0 ? "audio-volume-muted-symbolic" : big.v < 0.5 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic"
                   color: SystemStatus.muted ? Theme.errorInk : big.drawn > 0.12 ? "white" : Theme.textPrimary }
        }
        Txt { anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } width: implicitWidth
              text: SystemStatus.muted ? "Silenciado" : Math.round(SystemStatus.volume * 100) + "%"
              font.pixelSize: Theme.titleSize; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
              color: big.drawn > 0.9 ? "white" : Theme.textPrimary }
    }

    // lo demás se desplaza si no cabe (pantallas bajas o muchas apps)
    Item {
        width: parent.width; height: flick.height
        Flickable {
            id: flick
            width: parent.width; height: Math.min(list.implicitHeight, pop.height - 230)
            contentHeight: list.implicitHeight; clip: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: parent.width; spacing: Theme.space2

                // ── Por dónde suena ──
                Item {
                    visible: !pop.noOutput
                    width: parent.width; height: 28
                    Head { width: parent.width - 90; anchors.verticalCenter: parent.verticalCenter; topPadding: 0; text: "Suena por" }
                    GlassButton { visible: !pop.noOutput; anchors { right: parent.right; verticalCenter: parent.verticalCenter } height: 28; text: "Probar"; label: "Probar el sonido"
                                  onClicked: Notifs.play("listo", Prefs.sound === "ninguno" ? "anura" : Prefs.sound) }
                }
                Rectangle {
                    visible: pop.noOutput
                    width: parent.width; height: 52; radius: Theme.radiusSm; color: Theme.hoverTint
                    Icon { id: noIc; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; size: 18; themeName: "audio-speakers-symbolic"; opacity: 0.7 }
                    Column { anchors { left: noIc.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        Txt { width: parent.width; text: "No hay parlantes ni audífonos"; font.weight: Font.Medium; elide: Text.ElideRight }
                        Txt { width: parent.width; text: "Conecta unos y aparecen aquí"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight } }
                }
                Repeater {
                    model: pop.noOutput ? [] : pop.outputs
                    Choice { required property var modelData; text: pop.nice(modelData); icon: pop.outIcon(modelData); on: modelData === Pipewire.defaultAudioSink
                             onPicked: Pipewire.preferredDefaultAudioSink = modelData }
                }

                // ── Cada app ──
                Head { visible: pop.apps.length > 0 || !pop.noOutput; text: pop.apps.length ? "Apps" : "Ninguna app está sonando" }
                Repeater {
                    model: pop.apps
                    Rectangle {
                        id: row
                        required property var modelData
                        readonly property var route: pop.canRoute ? pop.routeOf(modelData) : undefined
                        readonly property bool open: pop.choosing === String(modelData.id)
                        width: list.width; height: rowCol.implicitHeight + Theme.space3 * 2; radius: Theme.radiusMd; color: Theme.hoverTint
                        Icon { id: ri; x: Theme.space3; y: Theme.space3 + 2; themeName: pop.appIcon(row.modelData); size: 28; opacity: row.modelData.audio.muted ? 0.45 : 1 }
                        Column {
                            id: rowCol
                            y: Theme.space3
                            anchors { left: ri.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3 }
                            spacing: 3
                            Item {
                                width: parent.width; height: 32
                                Column {
                                    anchors { left: parent.left; right: pc.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                    Txt { width: parent.width; text: pop.label(row.modelData); font.weight: Font.Medium; elide: Text.ElideRight }
                                    Txt { visible: text !== ""; width: parent.width; text: pop.playing(row.modelData); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                                }
                                Txt { id: pc; anchors { right: mute.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter } width: implicitWidth
                                      text: pop.pct(row.modelData.audio); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 } }
                                IslandButton {
                                    id: mute
                                    anchors { right: parent.right; rightMargin: -Theme.space2; verticalCenter: parent.verticalCenter }
                                    label: (row.modelData.audio.muted ? "Activar " : "Silenciar ") + pop.label(row.modelData)
                                    onClicked: row.modelData.audio.muted = !row.modelData.audio.muted
                                    Icon { size: 14; tinted: true; themeName: row.modelData.audio.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"; color: row.modelData.audio.muted ? Theme.errorInk : Theme.textSecondary }
                                }
                            }
                            QSlider { width: parent.width; implicitHeight: 20; label: "Volumen de " + pop.label(row.modelData); value: row.modelData.audio.muted ? 0 : row.modelData.audio.volume
                                      onMoved: v => { row.modelData.audio.muted = false; row.modelData.audio.volume = v } }
                            Meter { width: parent.width; height: 3; source: row.modelData; on: !Prefs.calm; visible: !Prefs.calm }
                            // por dónde suena esta app: se elige de la lista
                            Rectangle {
                                visible: !!row.route
                                width: Math.min(parent.width, outRow.implicitWidth + Theme.space3 * 2); height: 26; radius: 13
                                color: outArea.containsMouse || row.open ? Theme.tonalContainer : Theme.isDark ? Theme.surfaceHigh : Qt.alpha(Theme.textPrimary, 0.07)
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                readonly property var out: row.route ? pop.outputs.find(o => o.name === row.route.sink) : undefined
                                Row { id: outRow; anchors.centerIn: parent; spacing: Theme.space1 + 2
                                    Icon { anchors.verticalCenter: parent.verticalCenter; size: 12; tinted: true; color: Theme.textSecondary; themeName: outRow.parent.out ? pop.outIcon(outRow.parent.out) : "audio-speakers-symbolic" }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 210); elide: Text.ElideRight; font.pixelSize: Theme.labelSize; text: outRow.parent.out ? pop.nice(outRow.parent.out) : "Elegir salida" }
                                    Icon { anchors.verticalCenter: parent.verticalCenter; size: 10; tinted: true; color: Theme.textSecondary; themeName: "go-down-symbolic"; rotation: row.open ? 180 : 0 } }
                                MouseArea { id: outArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pop.choosing = row.open ? "" : String(row.modelData.id) }
                                KeyArea { gap: 0; radius: 13; name: "Por dónde suena " + pop.label(row.modelData); onActivated: pop.choosing = row.open ? "" : String(row.modelData.id) }
                            }
                            Repeater {
                                model: row.open ? pop.outputs : []
                                Choice { required property var modelData; height: 34; text: pop.nice(modelData); icon: pop.outIcon(modelData); on: !!row.route && row.route.sink === modelData.name
                                         onPicked: pop.sendTo(row.modelData, modelData) }
                            }
                        }
                    }
                }

                // ── Micrófono: habla y mira si se mueve ──
                Head { text: pop.inputs.length ? "Micrófono" : "No hay micrófono conectado" }
                Rectangle {
                    id: mic
                    readonly property var node: Pipewire.defaultAudioSource
                    visible: pop.inputs.length > 0 && !!node?.audio
                    width: parent.width; height: micCol.implicitHeight + Theme.space3 * 2; radius: Theme.radiusMd; color: Theme.hoverTint
                    Column {
                        id: micCol
                        x: Theme.space3; y: Theme.space3; width: parent.width - Theme.space3 * 2; spacing: Theme.space2
                        Item {
                            width: parent.width; height: 24
                            Txt { anchors { left: parent.left; right: micPct.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter } text: mic.node ? pop.nice(mic.node) : ""; font.weight: Font.Medium; elide: Text.ElideRight }
                            Txt { id: micPct; anchors { right: micMute.left; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter } width: implicitWidth
                                  text: mic.node?.audio ? pop.pct(mic.node.audio) : ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 } }
                            IslandButton { id: micMute; anchors { right: parent.right; rightMargin: -Theme.space2; verticalCenter: parent.verticalCenter }
                                           label: SystemStatus.micMuted ? "Activar el micrófono" : "Silenciar el micrófono"; onClicked: SystemStatus.toggleMic()
                                           Icon { size: 14; tinted: true; themeName: SystemStatus.micMuted ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic"; color: SystemStatus.micMuted ? Theme.errorInk : Theme.textSecondary } }
                        }
                        QSlider { width: parent.width; implicitHeight: 20; label: "Volumen del micrófono"; value: mic.node?.audio && !mic.node.audio.muted ? mic.node.audio.volume : 0
                                  onMoved: v => { mic.node.audio.muted = false; mic.node.audio.volume = v } }
                        Meter { width: parent.width; height: 6; radius: 3; source: mic.node; on: mic.visible && !SystemStatus.micMuted }
                        Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; text: SystemStatus.micMuted ? "Silenciado: nadie te escucha" : "Habla: si la barra se mueve, te escuchan" }
                    }
                }
                Repeater {
                    model: pop.inputs.length > 1 ? pop.inputs : []
                    Choice { required property var modelData; text: pop.nice(modelData); icon: "audio-input-microphone-symbolic"; on: modelData === Pipewire.defaultAudioSource
                             onPicked: Pipewire.preferredDefaultAudioSource = modelData }
                }
                // filtro de ruido (PipeWire con WebRTC)
                Item {
                    visible: pop.inputs.length > 0
                    width: parent.width; height: 48
                    Column {
                        anchors { left: parent.left; leftMargin: Theme.space3; right: nsSwitch.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        Txt { width: parent.width; text: "Micrófono sin ruido"; font.weight: Font.Medium }
                        Txt { width: parent.width; text: "Quita ventilador y teclado en llamadas"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    }
                    Switch { id: nsSwitch; label: "Micrófono sin ruido"; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                             checked: SystemStatus.noiseSuppress; onToggled: on => SystemStatus.setNoiseSuppress(on) }
                }
            }
        }
        ScrollThumb { flick: flick; anchors { right: parent.right; rightMargin: -10 } }
    }
}
