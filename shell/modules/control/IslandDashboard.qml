import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import "../../theme"
import "../../components"
import "../../services"

// Panel de la Isla (Figma Frame 10): se despliega bajo la Isla Dinámica.
// Pestañas Inicio (saludo, reproductor, accesos rápidos, clima),
// Rendimiento (CPU, RAM, tiempo encendido) y Widgets (pomodoro).
OverlayWindow {
    id: win
    name: "dashboard"
    scrim: true          // sobre una ventana oscura no se sabía dónde terminaba el panel

    property int tab: 0
    property var hogs: []      // apps que más gastan (pestaña Rendimiento)
    // «librewolf» → «LibreWolf»: el nombre con que se la conoce, si tiene lanzador
    // nombres de procesos que no le dicen nada a nadie
    readonly property var procNames: ({ "llama-server": "Ribbit", "steamwebhelper": "Steam", "steam": "Steam", "whisper-cli": "Ribbit" })
    // el sistema corta los nombres de proceso a 15 letras («gnome-text-edit»): se busca la app cuyo programa empieza así
    function appName(n) { if (procNames[n]) return procNames[n]
                          const e = DesktopEntries.heuristicLookup(n) || (n.length === 15 ? DesktopEntries.applications.values.find(d => ((d.command || [])[0] || "").split("/").pop().indexOf(n) === 0) : null); return AppNames.label(e) || n }
    property int armedPid: -1  // app con «¿Cerrar…?» esperando confirmación
    readonly property var tabs: ["Inicio", "Rendimiento", "Widgets"]
    readonly property string userName: Prefs.shownName      // el nombre elegido en Personalizar › Perfil
    readonly property string greeting: {
        const h = Clock.now.getHours()
        return h < 5 ? "Buenas noches" : h < 12 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches"
    }

    onOpenChanged: if (open) { tab = Overlays.dashTab; month.reset(); Weather.refresh() } else { Overlays.dashTab = 0 }
    Connections {
        target: Overlays
        function onDashTabChanged() { if (Overlays.active === "dashboard") win.tab = Overlays.dashTab }
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusXl
        tint: Prefs.blurIslands ? Theme.menuGlass : Theme.glassElevated
        borderColor: Theme.panelBorder
        veil: Prefs.blurIslands
        width: 800
        height: Math.max(420, pages.implicitHeight + header.height + Theme.space6 * 3)
        x: (win.width - width) / 2
        y: win.topZone + Theme.space2 + (win.shown ? 0 : -8)
        opacity: win.shown ? 1 : 0
        transformOrigin: Item.Top
        property real s: win.shown ? 1 : 0.98
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on s { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        // asa
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: Theme.space2; width: 60; height: 4; radius: 2; color: Theme.surfaceHighest }

        // Pestañas con píldora deslizante
        Item {
            id: header
            x: Theme.space6; y: Theme.space6
            width: tabRow.implicitWidth; height: 36

            Rectangle {
                readonly property Item target: tabRep.count > win.tab ? tabRep.itemAt(win.tab) : null
                visible: !!target
                x: target ? target.x : 0
                y: 0
                width: target ? target.width : 0
                height: 36; radius: 18
                color: Theme.tonalContainer
                Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
                Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
            }

            Row {
                id: tabRow
                height: 36
                spacing: Theme.space2
                Repeater {
                    id: tabRep
                    model: win.tabs
                    Rectangle {
                        id: tb
                        required property string modelData
                        required property int index
                        readonly property bool active: win.tab === index
                        width: tabLbl.implicitWidth + Theme.space4 * 2
                        height: 36; radius: 18
                        color: active ? "transparent" : th.hovered ? Theme.pressTint : Theme.hoverTint
                        border.width: active ? 0 : 1
                        border.color: Theme.innerBorder
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Txt { id: tabLbl; anchors.centerIn: parent; width: implicitWidth; text: tb.modelData; font.weight: Font.Medium; color: tb.active ? Theme.inkOnTonal : Theme.textPrimary }
                        HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: win.tab = tb.index }
                    }
                }
            }
        }

        Connections { target: win; function onTabChanged() { tabIn.restart() } }
        ParallelAnimation {
            id: tabIn
            NumberAnimation { target: pages; property: "opacity"; from: 0; to: 1; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
            NumberAnimation { target: pagesShift; property: "y"; from: 6; to: 0; duration: Motion.medium; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve }
        }
        Item {
            id: pages
            transform: Translate { id: pagesShift }
            x: Theme.space6
            anchors.top: header.bottom
            anchors.topMargin: Theme.space6
            width: card.width - Theme.space6 * 2
            implicitHeight: [inicio, rend, widgets][win.tab].implicitHeight

            // ── Inicio ──
            Column {
                id: inicio
                width: parent.width
                spacing: Theme.space4
                visible: win.tab === 0
                Item {
                    width: parent.width
                    height: greet.implicitHeight
                    Column {
                        id: greet
                        width: parent.width - chip.width - Theme.space3
                        Txt { width: parent.width; text: win.greeting + ", " + win.userName; font.pixelSize: Theme.titleSize + 6; font.weight: Font.DemiBold }
                        Txt {
                            width: parent.width
                            text: Clock.now.toLocaleDateString(Qt.locale("es_ES"), "dddd d 'de' MMMM")
                            color: Theme.textSecondary
                        }
                    }
                    Rectangle {
                        id: chip
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: chipRow.implicitWidth + Theme.space4 * 2
                        height: 32; radius: 16
                        color: Theme.sunken(0.3)
                        border.width: 1; border.color: Theme.innerBorder
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: Theme.space2
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-system-time-symbolic"; size: 14 }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Encendido " + SystemStatus.uptimeText(); font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.space4
                    readonly property real half: (width - spacing) / 2

                    MonthCard { id: month; width: parent.half }
                    Column {
                        width: parent.half; spacing: Theme.space4
                        Rectangle {
                            width: parent.width; height: 150
                            radius: Theme.radiusLg
                            color: Theme.surfaceHigh
                            border.width: 1; border.color: Theme.innerBorder
                            Row {
                                x: Theme.space4; y: Theme.space4
                                spacing: Theme.space3
                                Icon { themeName: Weather.icon; size: 22 }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Weather.place !== "" ? "Clima · " + Weather.place : "Clima"; font.weight: Font.DemiBold }
                            }
                            // los dos días siguientes, arriba a la derecha
                            Row {
                                anchors { right: parent.right; rightMargin: Theme.space4; top: parent.top; topMargin: Theme.space4 }
                                spacing: Theme.space3
                                Repeater {
                                    model: Weather.days.slice(1, 3)
                                    Column {
                                        required property var modelData
                                        spacing: 2
                                        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: modelData.day; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                                        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: modelData.icon; size: 18 }
                                        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: modelData.max + "° · " + modelData.min + "°"; font.pixelSize: Theme.labelSize - 1 }
                                    }
                                }
                            }
                            Column {
                                x: Theme.space4
                                anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.space4
                                width: parent.width - Theme.space4 * 2
                                Txt {
                                    width: parent.width
                                    // Figma: «12° Nublado» en una línea (el estado, corto: hasta la primera coma o «en»)
                                    text: Weather.temp !== "" ? Weather.temp + " " + Weather.desc.split(/,| en /)[0] : "Sin datos del clima"
                                    font.pixelSize: Theme.titleSize + 2; font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }
                                Txt { width: parent.width; text: Weather.temp !== "" ? Weather.range : "Se requiere conexión a internet"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 150
                            radius: Theme.radiusLg
                            color: Theme.surfaceHigh
                            border.width: 1; border.color: Theme.innerBorder
                            Txt { x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; text: "Accesos rápidos"; font.weight: Font.DemiBold }
                            Grid {
                                x: Theme.space4; y: 48
                                columns: 2; spacing: Theme.space2
                                readonly property real cw: (parent.width - Theme.space4 * 2 - spacing) / 2
                                Repeater {
                                    model: [
                                        { t: "Captura", i: "camera-photo-symbolic", a: "shot" },
                                        { t: "Grabar",  i: "media-record-symbolic", a: "rec" },
                                        { t: "Terminal", i: "utilities-terminal-symbolic", a: "term" },
                                        { t: "Enfoque", i: "weather-clear-night-symbolic", a: "focus" }
                                    ]
                                    GlassButton {
                                        required property var modelData
                                        width: parent.cw; height: 40; radius: Theme.radiusXs + 2
                                        themeIcon: modelData.i; text: modelData.t
                                        // Enfoque encendido se ve relleno (en vez de un ✓ en el texto); Grabar con su punto rojo
                                        accent: modelData.a === "focus" && Notifs.doNotDisturb
                                        iconTint: modelData.a === "rec" ? Theme.error : "transparent"
                                        onClicked: {
                                            if (modelData.a === "shot") Overlays.capture()
                                            else if (modelData.a === "rec") Overlays.open("control")
                                            else if (modelData.a === "term") { Overlays.close(); Quickshell.execDetached(["kitty"]) }
                                            else Notifs.doNotDisturb = !Notifs.doNotDisturb
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                MediaCard { width: parent.width; showProgress: true; artSize: 100 }
            }

            // ── Rendimiento (Frame 10B) ──
            Column {
                id: rend
                width: parent.width
                spacing: Theme.space3
                visible: win.tab === 1
                Txt { width: parent.width; text: "Rendimiento del sistema"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
                Grid {
                    columns: 2; spacing: Theme.space3; width: parent.width
                    readonly property real cw: (width - spacing) / 2
                    // CPU y GPU: porcentaje grande, temperatura y línea de historial
                    Repeater {
                        model: [
                            { t: "CPU", i: "cpu", v: () => SystemStatus.cpu, h: () => SystemStatus.cpuHistory, temp: () => SystemStatus.cpuTemp, ok: () => true },
                            { t: "GPU", i: "gpu", v: () => SystemStatus.gpu, h: () => SystemStatus.gpuHistory, temp: () => SystemStatus.gpuTemp, ok: () => SystemStatus.hasGpu }
                        ]
                        Rectangle {
                            id: pc
                            required property var modelData
                            width: parent.cw; height: 132; radius: Theme.radiusLg
                            color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                            Row {
                                x: Theme.space4; y: Theme.space4; spacing: Theme.space2
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: pc.modelData.i === "cpu" ? "cpu-symbolic" : "video-display-symbolic"; size: 14 }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: pc.modelData.t; font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                visible: pc.modelData.temp() > 0
                                anchors.right: parent.right; anchors.rightMargin: Theme.space4; y: Theme.space4 - 2
                                width: tl.implicitWidth + Theme.space4; height: 22; radius: 11
                                color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                                Txt { id: tl; anchors.centerIn: parent; width: implicitWidth; text: pc.modelData.temp() + "°C"; font.pixelSize: Theme.labelSize - 1; color: Theme.textSecondary }
                            }
                            // sin lectura: se dice, en vez de una raya suelta
                            Txt { visible: !pc.modelData.ok(); x: Theme.space4; y: 48; width: parent.width - Theme.space4 * 2; wrapMode: Text.WordWrap
                                  text: "El uso de la gráfica no está disponible en este equipo"; color: Theme.textSecondary }
                            // cifra y, a su lado, cómo va la carga (con color de estado)
                            Row {
                                visible: pc.modelData.ok()
                                x: Theme.space4; y: 44; spacing: Theme.space3
                                readonly property real v: pc.modelData.v()
                                readonly property color tone: v >= 0.85 ? Theme.error : v >= 0.6 ? Theme.warning : Theme.success
                                // cifra grande y la unidad más chica y atenuada, sobre la misma línea base
                                Item {
                                    id: pv
                                    readonly property real v: parent.v
                                    width: pvNum.implicitWidth + (pvUnit.visible ? pvUnit.implicitWidth + 2 : 0); height: pvNum.implicitHeight
                                    Txt {
                                        id: pvNum; width: implicitWidth
                                        text: pc.modelData.ok() ? Math.round(pv.v * 100) : "—"
                                        font.pixelSize: 32; font.weight: Font.Bold; font.features: { "tnum": 1 }
                                    }
                                    Txt {
                                        id: pvUnit; visible: pc.modelData.ok()
                                        anchors { left: pvNum.right; leftMargin: 2; baseline: pvNum.baseline }
                                        width: implicitWidth; text: "%"; color: Theme.textSecondary
                                        font.pixelSize: 18; font.weight: Font.DemiBold
                                    }
                                }
                                Rectangle {
                                    visible: pc.modelData.ok()
                                    anchors.verticalCenter: pv.verticalCenter
                                    width: st.implicitWidth + 16; height: 22; radius: 11
                                    color: Qt.alpha(parent.tone, 0.16); border.width: 1; border.color: Qt.alpha(parent.tone, 0.5)
                                    Txt { id: st; anchors.centerIn: parent; width: implicitWidth; font.pixelSize: Theme.labelSize - 1; font.weight: Font.DemiBold; color: parent.parent.tone
                                          text: parent.parent.v >= 0.85 ? "Muy alto" : parent.parent.v >= 0.6 ? "Alto" : parent.parent.v >= 0.25 ? "Moderado" : "Tranquilo" }
                                }
                            }
                            Canvas {
                                id: spark
                                visible: pc.modelData.ok()
                                x: Theme.space4; y: 96; width: parent.width - Theme.space4 * 2; height: 24
                                readonly property var pts: pc.modelData.h()
                                onPtsChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d"); c.reset()
                                    const p = pts; if (p.length < 2) return
                                    const g = c.createLinearGradient(0, 0, width, 0)
                                    g.addColorStop(0, Theme.accentPurple); g.addColorStop(1, Qt.lighter(Theme.accentPurple, 1.4))
                                    c.strokeStyle = g; c.lineWidth = 2; c.lineJoin = "round"; c.beginPath()
                                    p.forEach((v, i) => { const x = width - (p.length - 1 - i) / 39 * width, y = height - 2 - v * (height - 4); i ? c.lineTo(x, y) : c.moveTo(x, y) })
                                    c.stroke()
                                }
                            }
                        }
                    }
                    // RAM y disco: anillo con porcentaje
                    Repeater {
                        model: [
                            { t: "RAM", v: () => SystemStatus.ram, d: () => SystemStatus.ramUsedGb.toFixed(1) + " / " + Math.round(SystemStatus.ramTotalGb) + " GB", f: () => (SystemStatus.ramTotalGb - SystemStatus.ramUsedGb).toFixed(1) + " GB libres" },
                            { t: "Disco", v: () => SystemStatus.diskTotalGb > 0 ? SystemStatus.diskUsedGb / SystemStatus.diskTotalGb : 0, d: () => Math.round(SystemStatus.diskUsedGb) + " / " + Math.round(SystemStatus.diskTotalGb) + " GB", f: () => Math.round(SystemStatus.diskTotalGb - SystemStatus.diskUsedGb) + " GB libres" }
                        ]
                        Rectangle {
                            id: rc
                            required property var modelData
                            width: parent.cw; height: 112; radius: Theme.radiusLg
                            color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                            Canvas {
                                id: ring
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                                width: 60; height: 60
                                readonly property real v: rc.modelData.v()
                                onVChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d"); c.reset(); c.lineWidth = 6; c.lineCap = "round"
                                    c.strokeStyle = Theme.hoverTint; c.beginPath(); c.arc(30, 30, 26, 0, Math.PI * 2); c.stroke()
                                    c.strokeStyle = v >= 0.9 ? Theme.error : v >= 0.75 ? Theme.warning : Theme.accentPurple; c.beginPath(); c.arc(30, 30, 26, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.01, v)); c.stroke()
                                }
                                Txt { anchors.centerIn: parent; width: implicitWidth; text: Math.round(ring.v * 100) + "%"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                            }
                            Column {
                                anchors { left: ring.right; leftMargin: Theme.space4; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; text: rc.modelData.t; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 1 }
                                Txt { width: parent.width; text: rc.modelData.d(); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                                // lo que queda libre, en verde si sobra y en ámbar o rojo si se acaba
                                Txt { width: parent.width; text: rc.modelData.f(); font.pixelSize: Theme.labelSize; font.weight: Font.Medium; elide: Text.ElideRight
                                      color: ring.v >= 0.9 ? Theme.error : ring.v >= 0.75 ? Theme.warning : Theme.success }
                            }
                        }
                    }
                }
                // ── Presión del sistema (PSI): cuánto tiempo algo tuvo que esperar por CPU, memoria o disco ──
                // el uso al 100 % no siempre es un problema; la espera sí (se nota como tirones)
                Txt { width: parent.width; text: "Fluidez · últimos 10 segundos"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                Row {
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: [["Procesador", () => SystemStatus.psiCpu], ["Memoria", () => SystemStatus.psiMem], ["Disco", () => SystemStatus.psiIo]]
                        Rectangle {
                            required property var modelData
                            readonly property real p: modelData[1]()
                            readonly property color tone: p >= 25 ? Theme.error : p >= 5 ? Theme.warning : Theme.success
                            width: (parent.width - Theme.space2 * 2) / 3; height: 44; radius: Theme.radiusMd
                            color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                            Rectangle { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: parent.tone }
                            Column {
                                x: Theme.space3 + 8 + Theme.space2; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - Theme.space2
                                Txt { width: parent.width; text: modelData[0]; font.pixelSize: Theme.labelSize; color: Theme.textSecondary; elide: Text.ElideRight }
                                Txt { width: parent.width; text: parent.parent.p < 5 ? "Fluido" : parent.parent.p < 25 ? "Algo lento" : "Saturado"
                                      font.pixelSize: Theme.labelSize + 1; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; elide: Text.ElideRight }
                            }
                        }
                    }
                }
                Txt { width: parent.width; text: "Perfil de energía"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                Rectangle {
                    width: parent.width; height: 44; radius: 22
                    color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                    opacity: SystemStatus.powerProfile === "" ? 0.5 : 1
                    Row {
                        anchors.fill: parent; anchors.margins: 4
                        Repeater {
                            model: [["power-saver", "Ahorro", "battery-level-50-symbolic"], ["balanced", "Equilibrado", "power-profile-balanced-symbolic"], ["performance", "Rendimiento", "power-profile-performance-symbolic"]]
                            Rectangle {
                                required property var modelData
                                readonly property bool on: (SystemStatus.powerProfile || "balanced") === modelData[0]
                                width: parent.width / 3; height: parent.height; radius: height / 2
                                color: on ? "transparent" : "transparent"
                                gradient: on ? pg : null
                                Gradient { id: pg; orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.tonalContainer } GradientStop { position: 1; color: Theme.tonalContainer } }
                                Row {
                                    anchors.centerIn: parent; spacing: Theme.space2
                                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData[2]; size: 12; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: modelData[1]; font.weight: parent.parent.on ? Font.DemiBold : Font.Normal; color: parent.parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                                }
                                MouseArea { anchors.fill: parent; enabled: SystemStatus.powerProfile !== ""; cursorShape: Qt.PointingHandCursor; onClicked: SystemStatus.setPowerProfile(modelData[0]) }
                            }
                        }
                    }
                }
                // qué hace el perfil elegido (o por qué no se puede cambiar)
                Txt { width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
                      text: SystemStatus.powerProfile === "" ? "Este equipo no admite perfiles de energía"
                          : ({ "power-saver": "Reduce el consumo y prolonga la batería. Puede disminuir el rendimiento",
                               "balanced": "Equilibrio entre rendimiento y consumo para el uso diario",
                               "performance": "Máximo rendimiento para juegos y tareas exigentes. Aumenta el consumo de batería" })[SystemStatus.powerProfile] ?? "" }

                // ── Liberar memoria: cierra Steam si no hay un juego abierto, descarga el modelo de Ribbit y borra las miniaturas guardadas (se rehacen solas) ──
                Process {
                    id: freeProc
                    command: ["sh", "-c", 'a=$(awk \'/MemAvailable/{print $2}\' /proc/meminfo); s=0; if pgrep -x steam >/dev/null && ! pgrep -f "SteamLaunch AppId=" >/dev/null; then b=$(sed -n \'s/^[[:space:]]*"path"[[:space:]]*"\\(.*\\)"/\\1/p\' "$HOME/.local/share/Steam/steamapps/libraryfolders.vdf" 2>/dev/null | while IFS= read -r p; do find "$p/steamapps/downloading" -type f -mmin -1 -print -quit 2>/dev/null; done); if [ -n "$b" ]; then s=2; else s=1; timeout 5 steam -shutdown >/dev/null 2>&1; i=0; while pgrep -x steam >/dev/null && [ $i -lt 20 ]; do sleep 0.5; i=$((i+1)); done; fi; fi; t=$(du -sm "$HOME/.cache/thumbnails" 2>/dev/null | cut -f1); rm -rf "$HOME/.cache/thumbnails/"*; sleep 2; b=$(awk \'/MemAvailable/{print $2}\' /proc/meminfo); echo "$(( (b - a) / 1024 )) ${t:-0} $s"']
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const f = text.trim().split(" "), ram = Math.max(0, parseInt(f[0]) || 0), th = parseInt(f[1]) || 0
                            Notifs.toast("Memoria liberada", (f[2] === "1" ? "Steam cerrado · " : f[2] === "2" ? "Steam sigue abierto porque está descargando · " : "") + (ram > 0 ? ram + " MB adicionales de RAM disponibles" : "La memoria ya estaba optimizada") + (th > 0 ? " · " + th + " MB de miniaturas eliminadas" : ""), "edit-clear-all-symbolic")
                        }
                    }
                }
                Row {
                    spacing: Theme.space2
                    GlassButton {
                        text: "Liberar memoria"; themeIcon: "edit-clear-all-symbolic"
                        onClicked: { Ribbit.unload(); freeProc.running = true }
                    }
                    GlassButton {
                        text: "Copiar diagnóstico"; themeIcon: "edit-copy-symbolic"
                        onClicked: SystemStatus.copyDiagnostics()
                    }
                }

                // ── Apps que más gastan: las 3 de tu sesión con más CPU (o RAM), con botón para cerrarlas ──
                Txt { width: parent.width; text: "Apps con mayor consumo"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                Process {
                    id: topProc
                    // Gasto por app, no por proceso: las pestañas y ayudantes del navegador («Isolated Web Co»…) se suman a su
                    // app y «Cerrar» la cierra entera. El dueño es el proceso más alto por debajo del escritorio.
                    command: ["sh", "-c", "ps -u \"$(id -u)\" -o pid=,ppid=,pcpu=,rss=,comm="]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const skip = /^(qs|quickshell|Hyprland|hypr.*|start-hyprland|ps|sh|bash|zsh|fish|grep|sleep|systemd|\(sd-pam\)|pipewire.*|wireplumber|dbus-.*|xdg-.*|anura-.*|Xwayland|gnome-keyring-d|at-spi.*|gvfs.*|polkit.*|ibus.*|fcitx5?|obex.*|gamemoded|swayosd.*|uwsm.*|sddm.*|gnome-session.*|kded\d*|nm-applet|blueman.*|udiskie|wl-paste|wl-copy|ollama|timeout|setsid|env|VBox.*)$/
                            const all = {}
                            for (const l of text.split("\n")) {
                                const f = l.trim().split(/\s+/)
                                if (f.length > 4) all[f[0]] = { pid: parseInt(f[0]), up: f[1], cpu: parseFloat(f[2]), mb: parseInt(f[3]) / 1024, name: f.slice(4).join(" ") }
                            }
                            const apps = {}, box = /^(bwrap|srt-bwrap|pv-bwrap|pressure-vessel.*|pv-adverb|flatpak.*|reaper)$/
                            for (const k in all) {
                                const p = all[k]
                                if (skip.test(p.name)) continue
                                let top = p
                                while (all[top.up] && !skip.test(all[top.up].name)) top = all[top.up]
                                const a = apps[top.pid] ?? (apps[top.pid] = { pid: top.pid, cpu: 0, mb: 0, big: 0, name: win.appName(top.name), box: box.test(top.name) })
                                a.cpu += p.cpu; a.mb += p.mb
                                // «bwrap» es la caja que aísla a Steam y a las apps de Flatpak: se muestra la app que lleva dentro
                                if (a.box && !box.test(p.name) && p.mb > a.big) { a.big = p.mb; a.name = win.appName(p.name) }
                            }
                            win.hogs = Object.values(apps).filter(a => a.cpu >= 1 || a.mb >= 200)
                                             .sort((a, b) => b.cpu - a.cpu || b.mb - a.mb).slice(0, 3).map(a => ({ pid: a.pid, cpu: a.cpu, mb: Math.round(a.mb), name: a.name }))
                        }
                    }
                }
                // la lista no se refresca mientras un «¿Cerrar…?» espera el segundo clic
                Timer { interval: 3000; repeat: true; triggeredOnStart: true; running: win.open && win.tab === 1 && win.armedPid < 0; onTriggered: topProc.running = true }
                Timer { id: disarm; interval: 3000; onTriggered: win.armedPid = -1 }
                Txt {
                    visible: win.hogs.length === 0
                    width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                    text: "Ninguna app presenta un consumo elevado"
                }
                Column {
                    width: parent.width; spacing: Theme.space2
                    Repeater {
                        model: win.hogs
                        Rectangle {
                            required property var modelData
                            width: parent.width; height: 44; radius: Theme.radiusMd
                            color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                            Txt {
                                anchors { left: parent.left; leftMargin: Theme.space4; right: hogInfo.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                text: modelData.name; font.weight: Font.Medium; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                            }
                            Txt {
                                id: hogInfo
                                anchors { right: hogKill.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
                                text: Math.round(modelData.cpu) + " % CPU · " + modelData.mb + " MB"
                            }
                            // dos pasos: el primer clic pregunta, el segundo (dentro de 3 s) cierra. Se pide cerrar
                            // por las buenas (SIGTERM). Solo aparecen procesos de tu usuario: nada del sistema
                            GlassButton {
                                id: hogKill
                                readonly property bool armed: win.armedPid === modelData.pid
                                anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                                text: armed ? "¿Cerrar " + modelData.name + "?" : "Cerrar"; danger: true
                                onClicked: {
                                    if (!armed) { win.armedPid = modelData.pid; disarm.restart(); return }
                                    win.armedPid = -1
                                    if (modelData.name === "Ribbit") Ribbit.unload()
                                    else if (modelData.name === "Steam") Quickshell.execDetached(["steam", "-shutdown"])
                                    else Quickshell.execDetached(["kill", String(modelData.pid)])
                                    topProc.running = true
                                }
                            }
                        }
                    }
                }
            }

            // ── Widgets (Frame 10C) ──
            Column {
                id: widgets
                width: parent.width
                spacing: Theme.space3
                visible: win.tab === 2
                Txt { width: parent.width; text: "Tus widgets"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
                Row {
                    width: parent.width; spacing: Theme.space3
                    // notas: las primeras tareas del widget de Tareas
                    Rectangle {
                        width: parent.width; height: 44 + tkCol.height + Theme.space3 + 40 + Theme.space4; radius: Theme.radiusLg
                        color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                        // son las tareas del widget del escritorio: se titulan así y cuentan las pendientes
                        Txt { x: Theme.space4; y: Theme.space3; width: 120; text: "Tareas"; font.weight: Font.DemiBold }
                        Txt { anchors.right: parent.right; anchors.rightMargin: Theme.space4; y: Theme.space3; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                              readonly property int pend: Desk.tasks.filter(t => !t.done).length
                              text: Desk.tasks.length === 0 ? "" : pend === 0 ? "Tareas completadas" : pend === 1 ? "1 pendiente" : pend + " pendientes" }
                        Column {
                            id: tkCol
                            x: Theme.space4; y: 44; width: parent.width - Theme.space4 * 2; spacing: Theme.space2
                            Repeater {
                                model: Desk.tasks.slice(0, 4)
                                Row {
                                    required property var modelData
                                    required property int index
                                    width: parent.width; spacing: Theme.space2
                                    Rectangle {
                                        width: 18; height: 18; radius: 5
                                        color: modelData.done ? Theme.accentPurple : "transparent"
                                        border.width: modelData.done ? 0 : 1.5; border.color: Theme.textSecondary
                                        Icon { anchors.centerIn: parent; visible: modelData.done; themeName: "object-select-symbolic"; size: 10; color: "white" }
                                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Desk.toggleTask(index) }
                                    }
                                    Txt { width: parent.width - 26; text: modelData.text; color: modelData.done ? Theme.textSecondary : Theme.textPrimary; font.strikeout: modelData.done; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                                }
                            }
                            Txt { visible: Desk.tasks.length === 0; width: parent.width; text: "No hay tareas. Agrega la primera abajo."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 3 }
                        }
                        // agregar sin salir del panel: antes había que ir al widget del escritorio
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space4 }
                            height: 40; radius: Theme.radiusMd
                            color: Theme.surfaceHigh; border.width: 1; border.color: tkIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                            Txt { id: tkPlus; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "+"; color: Theme.accentPurple; font.pixelSize: Theme.bodySize + 2 }
                            TextInput {
                                id: tkIn
                                anchors { left: tkPlus.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                                clip: true; selectByMouse: true
                                Accessible.role: Accessible.EditableText; Accessible.name: "Tarea nueva"
                                onAccepted: { Desk.addTask(text); text = "" }
                                Keys.onEscapePressed: Overlays.close()
                                Txt { anchors.fill: parent; visible: tkIn.text === ""; text: "Agregar una tarea"; color: Theme.textSecondary }
                            }
                        }
                    }
                }
                // enfoque y nota: los mismos del escritorio, sin tener que ponerlos ahí
                Row {
                    id: duo
                    width: parent.width; spacing: Theme.space3
                    Rectangle {
                        width: (duo.width - duo.spacing) / 2; height: 148; radius: Theme.radiusLg
                        color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                        Txt { x: Theme.space4; y: Theme.space3; width: parent.width - Theme.space4 * 2; text: "Pomodoro"; font.weight: Font.DemiBold }
                        Txt { anchors.right: parent.right; anchors.rightMargin: Theme.space4; y: Theme.space3; width: implicitWidth; text: Focus.onBreak ? "Descanso" : "Enfoque"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                        Txt { x: Theme.space4; y: 38; width: implicitWidth; text: Focus.text; font.pixelSize: 32; font.weight: Font.Bold; font.features: { "tnum": 1 } }
                        Rectangle {
                            x: Theme.space4; y: 84; width: parent.width - Theme.space4 * 2; height: 6; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.1)
                            Rectangle { visible: Focus.progress > 0; width: Math.max(6, parent.width * Focus.progress); height: 6; radius: 3; color: Focus.onBreak ? Theme.success : Theme.accentPurple }
                        }
                        Row {
                            x: Theme.space4; y: 102; spacing: Theme.space2
                            GlassButton { height: 34; accent: !Focus.running; text: Focus.running ? "Pausar" : Focus.progress > 0 ? "Seguir" : "Empezar"; onClicked: Focus.toggle() }
                            GlassButton { height: 34; text: "Reiniciar"; enabled: Focus.progress > 0; opacity: enabled ? 1 : 0.4; onClicked: Focus.reset() }
                        }
                    }
                    Rectangle {
                        width: (duo.width - duo.spacing) / 2; height: 148; radius: Theme.radiusLg
                        color: Theme.surfaceHigh; border.width: 1; border.color: ntIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
                        Txt { x: Theme.space4; y: Theme.space3; width: 120; text: "Nota rápida"; font.weight: Font.DemiBold }
                        Flickable {
                            id: ntF
                            anchors { fill: parent; leftMargin: Theme.space4; rightMargin: Theme.space4; topMargin: 40; bottomMargin: Theme.space3 }
                            contentHeight: Math.max(height, ntIn.implicitHeight); clip: true; boundsBehavior: Flickable.StopAtBounds
                            TextEdit {
                                id: ntIn
                                width: ntF.width; height: ntF.contentHeight
                                text: Desk.notes; wrapMode: TextEdit.Wrap; selectByMouse: true
                                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.labelSize + 1
                                Accessible.role: Accessible.EditableText; Accessible.name: "Nota rápida"
                                onTextChanged: if (text !== Desk.notes) Desk.setNotes(text)
                                onCursorRectangleChanged: if (activeFocus) ntF.contentY = Math.max(0, Math.min(ntF.contentHeight - ntF.height, cursorRectangle.y + cursorRectangle.height > ntF.contentY + ntF.height ? cursorRectangle.y + cursorRectangle.height - ntF.height : Math.min(ntF.contentY, cursorRectangle.y)))
                                Keys.onEscapePressed: Overlays.close()
                                Txt { width: parent.width; visible: ntIn.text === ""; text: "Escribe una nota. Se guarda automáticamente."; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap }
                            }
                        }
                    }
                }
                // dispositivos con batería
                Rectangle {
                    width: parent.width; height: 78; radius: Theme.radiusLg
                    color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder
                    Txt { x: Theme.space4; y: Theme.space3; width: 200; text: "Dispositivos"; font.weight: Font.DemiBold }
                    Row {
                        id: devRow
                        x: Theme.space4; y: 40; spacing: Theme.space6; width: parent.width - Theme.space4 * 2
                        // la barra ocupa lo que haya: con un solo aparato quedaba media tarjeta vacía
                        readonly property real bar: Math.max(70, (width - spacing * Math.max(0, devs.length - 1)) / Math.max(1, devs.length) - 14 - 96 - Theme.space2 * 2)
                        readonly property var devs: [{ n: "Este equipo", i: "computer-symbolic", v: SystemStatus.battery, ok: SystemStatus.hasBattery, ch: SystemStatus.charging, sub: SystemStatus.batteryTime }]
                            .concat(Bluetooth.devices.values.filter(d => d.connected && d.batteryAvailable).map(d => ({ n: d.name, i: "audio-headphones-symbolic", v: d.battery, ok: true })))
                            .filter(d => d.ok)
                        Repeater {
                            model: parent.devs
                            Row {
                                required property var modelData
                                spacing: Theme.space2
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 14 }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 3
                                    Txt { width: devRow.bar; text: modelData.n; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                                    Rectangle {
                                        width: devRow.bar; height: 6; radius: 3; color: Qt.alpha(Theme.textPrimary, 0.1)
                                        // verde cargando, rojo si queda poco
                                        Rectangle { width: Math.max(6, parent.width * modelData.v); height: 6; radius: 3
                                                    color: modelData.ch ? Theme.success : modelData.v <= 0.15 ? Theme.error : Theme.accentPurple }
                                    }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    Row { spacing: 2
                                        Icon { visible: !!modelData.ch; anchors.verticalCenter: parent.verticalCenter; themeName: "battery-full-charging-symbolic"; size: 12; color: Theme.success; tinted: true }
                                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Math.round(modelData.v * 100) + "%"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold } }
                                    Txt { visible: !!modelData.sub; width: implicitWidth; text: modelData.sub ?? ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1 }
                                }
                            }
                        }
                        Txt { visible: parent.devs.length === 0; width: 300; text: "No hay dispositivos con batería"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                    }
                }
                GlassButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "+  Añadir o editar widgets"
                    onClicked: Overlays.open("widgets")
                }
            }
        }
    }
}
