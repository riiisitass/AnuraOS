import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Panel de la Isla (Figma Frame 10): se despliega bajo la Isla Dinámica.
// Pestañas Inicio (saludo, reproductor, accesos rápidos, clima),
// Rendimiento (CPU, RAM, tiempo encendido) y Widgets (pomodoro).
OverlayWindow {
    id: win
    name: "dashboard"

    property int tab: 0
    readonly property var tabs: ["Inicio", "Rendimiento", "Widgets"]
    readonly property string userName: {
        const u = Quickshell.env("USER") || "liveuser"
        return u.charAt(0).toUpperCase() + u.slice(1)
    }
    readonly property string greeting: {
        const h = Clock.now.getHours()
        return h < 6 ? "Buenas noches" : h < 12 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches"
    }

    onOpenChanged: { SystemStatus.sampling = open; if (open) { tab = 0; weather.refresh() } }

    // ── Clima (wttr.in, por ubicación de red; se refresca cada 30 min) ──
    QtObject {
        id: weather
        property string temp: ""
        property string desc: ""
        property string range: ""
        property string icon: "weather-overcast-symbolic"
        property real fetched: 0
        function refresh() {
            if (Date.now() - fetched < 30 * 60 * 1000 && temp !== "") return
            weatherProc.running = true
        }
    }
    Process {
        id: weatherProc
        command: ["curl", "-sf", "--max-time", "6", "https://wttr.in/?format=j1&lang=es"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const c = j.current_condition[0], d = j.weather[0]
                    weather.temp = c.temp_C + "°"
                    weather.desc = (c.lang_es && c.lang_es[0].value) || c.weatherDesc[0].value
                    weather.range = "Máx " + d.maxtempC + "° · Mín " + d.mintempC + "°"
                    const code = parseInt(c.weatherCode)
                    weather.icon = code === 113 ? "weather-clear-symbolic"
                                 : code === 116 ? "weather-few-clouds-symbolic"
                                 : code >= 200 && code < 300 || code >= 386 ? "weather-storm-symbolic"
                                 : [176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].includes(code) ? "weather-showers-symbolic"
                                 : code >= 320 && code < 380 || code === 179 ? "weather-snow-symbolic"
                                 : "weather-overcast-symbolic"
                    weather.fetched = Date.now()
                } catch (e) { weather.temp = "" }
            }
        }
    }

    // ── Pomodoro ──
    QtObject {
        id: pomo
        property int total: 25 * 60
        property int left: total
        property bool running: false
        property bool onBreak: false
        function text() { return Math.floor(left / 60) + ":" + String(left % 60).padStart(2, "0") }
        function reset() { running = false; onBreak = false; total = 25 * 60; left = total }
    }
    Timer {
        interval: 1000; repeat: true; running: pomo.running
        onTriggered: {
            if (--pomo.left > 0) return
            pomo.onBreak = !pomo.onBreak
            pomo.total = (pomo.onBreak ? 5 : 25) * 60
            pomo.left = pomo.total
            Notifs.toast(pomo.onBreak ? "¡Hora de un descanso!" : "De vuelta al enfoque", pomo.onBreak ? "5 minutos de pausa" : "25 minutos de trabajo", "alarm-symbolic")
        }
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: 28
        width: 800
        height: Math.max(420, pages.implicitHeight + header.height + Theme.space6 * 3)
        x: (win.width - width) / 2
        y: win.topZone + Theme.space2
        opacity: win.shown ? 1 : 0
        transformOrigin: Item.Top
        property real s: win.shown ? 1 : 0.92
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // asa
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: Theme.space2; width: 60; height: 4; radius: 2; color: Theme.borderSpecular }

        // Pestañas
        Row {
            id: header
            x: Theme.space6; y: Theme.space6
            height: 36
            spacing: Theme.space2
            Repeater {
                model: win.tabs
                Rectangle {
                    id: tb
                    required property string modelData
                    required property int index
                    readonly property bool active: win.tab === index
                    width: tl.implicitWidth + Theme.space4 * 2
                    height: 36; radius: 18
                    color: active ? Theme.accentPurple : th.hovered ? Theme.pressTint : Theme.hoverTint
                    border.width: active ? 0 : 1
                    border.color: Theme.borderSpecular
                    Txt { id: tl; anchors.centerIn: parent; width: implicitWidth; text: tb.modelData; font.weight: Font.Medium; color: tb.active ? "white" : Theme.textPrimary }
                    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.tab = tb.index }
                }
            }
        }

        Item {
            id: pages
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
                        color: Qt.rgba(0, 0, 0, 0.3)
                        border.width: 1; border.color: Theme.borderSpecular
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: Theme.space2
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-system-time-symbolic"; size: 14 }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Encendido " + SystemStatus.uptimeText(); font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
                        }
                    }
                }

                MediaCard { width: parent.width; showProgress: true; artSize: 100 }

                Row {
                    width: parent.width
                    spacing: Theme.space4
                    readonly property real half: (width - spacing) / 2

                    Rectangle {
                        width: parent.half; height: 150
                        radius: Theme.radiusLg
                        color: Theme.hoverTint
                        border.width: 1; border.color: Theme.borderSpecular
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
                                    { t: Notifs.doNotDisturb ? "Enfoque ✓" : "Enfoque", i: "weather-clear-night-symbolic", a: "focus" }
                                ]
                                GlassButton {
                                    required property var modelData
                                    width: parent.cw; height: 40; radius: Theme.radiusXs + 2
                                    themeIcon: modelData.i; text: modelData.t
                                    onClicked: {
                                        if (modelData.a === "shot") { Overlays.close(); Quickshell.execDetached(["sh", "-c", "sleep 0.3; command -v ranitax-screenshot >/dev/null && exec ranitax-screenshot zona"]) }
                                        else if (modelData.a === "rec") Overlays.open("control")
                                        else if (modelData.a === "term") { Overlays.close(); Quickshell.execDetached(["kitty"]) }
                                        else Notifs.doNotDisturb = !Notifs.doNotDisturb
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.half; height: 150
                        radius: Theme.radiusLg
                        color: Theme.hoverTint
                        border.width: 1; border.color: Theme.borderSpecular
                        Row {
                            x: Theme.space4; y: Theme.space4
                            spacing: Theme.space3
                            Icon { themeName: weather.icon; size: 22 }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "Clima"; font.weight: Font.DemiBold }
                        }
                        Column {
                            x: Theme.space4
                            anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.space4
                            width: parent.width - Theme.space4 * 2
                            Txt {
                                width: parent.width
                                text: weather.temp !== "" ? weather.temp : "Sin datos del clima"
                                font.pixelSize: Theme.titleSize + 6; font.weight: Font.DemiBold
                            }
                            Txt { width: parent.width; visible: weather.desc !== ""; text: weather.desc; font.weight: Font.Medium }
                            Txt { width: parent.width; text: weather.temp !== "" ? weather.range : "Se necesita conexión a internet"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                        }
                    }
                }
            }

            // ── Rendimiento ──
            Column {
                id: rend
                width: parent.width
                spacing: Theme.space4
                visible: win.tab === 1
                Repeater {
                    model: [
                        { t: "Procesador", v: () => SystemStatus.cpu, d: () => Math.round(SystemStatus.cpu * 100) + " %" },
                        { t: "Memoria",    v: () => SystemStatus.ram, d: () => SystemStatus.ramUsedGb.toFixed(1) + " de " + SystemStatus.ramTotalGb.toFixed(1) + " GB" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: rend.width; height: 84
                        radius: Theme.radiusLg
                        color: Theme.hoverTint
                        border.width: 1; border.color: Theme.borderSpecular
                        Txt { x: Theme.space4; y: Theme.space4; width: 200; text: modelData.t; font.weight: Font.DemiBold }
                        Txt { anchors.right: parent.right; anchors.rightMargin: Theme.space4; y: Theme.space4; width: implicitWidth; text: modelData.d(); color: Theme.textSecondary; font.features: { "tnum": 1 } }
                        Rectangle {
                            x: Theme.space4; y: 52
                            width: parent.width - Theme.space4 * 2; height: 8; radius: 4
                            color: Theme.hoverTint
                            Rectangle {
                                width: Math.max(8, parent.width * modelData.v()); height: 8; radius: 4
                                Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.accentPurple }
                                    GradientStop { position: 1.0; color: Theme.accentCyan }
                                }
                            }
                        }
                    }
                }
                Txt { width: parent.width; text: "Encendido hace " + SystemStatus.uptimeText(); color: Theme.textSecondary }
            }

            // ── Widgets ──
            Column {
                id: widgets
                width: parent.width
                spacing: Theme.space4
                visible: win.tab === 2
                Rectangle {
                    width: parent.width; height: 170
                    radius: Theme.radiusLg
                    color: Theme.hoverTint
                    border.width: 1; border.color: Theme.borderSpecular
                    Column {
                        x: Theme.space6; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width / 2
                        spacing: 4
                        Txt { width: parent.width; text: pomo.onBreak ? "Descanso" : "Pomodoro"; color: Theme.textSecondary; font.weight: Font.Medium }
                        Txt { width: parent.width; text: pomo.text(); font.pixelSize: 48; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space2
                        GlassButton { accent: !pomo.running; text: pomo.running ? "Pausar" : "Empezar"; onClicked: pomo.running = !pomo.running }
                        GlassButton { text: "Reiniciar"; onClicked: pomo.reset() }
                    }
                }
            }
        }
    }
}
