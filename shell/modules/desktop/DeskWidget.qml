import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Un widget de escritorio (Figma Frames 7 y 25) en su propia capa «bottom»:
// queda bajo las ventanas, se arrastra desde cualquier parte libre y guarda
// su posición en Desk. El contenido depende de `wid`.
PanelWindow {
    id: win

    required property string wid
    required property var screenRef
    screen: screenRef
    readonly property var meta: Desk.info(wid)
    readonly property var pos: Desk.widgets.find(w => w.id === wid) ?? { x: 100, y: 120 }
    // opciones propias del widget (clic derecho › opciones)
    function o(k, d) { return Desk.opt(wid, k, d) }
    readonly property real sz: ({ chico: 0.85, normal: 1, grande: 1.2 })[o("size", "normal")] ?? 1
    readonly property real cw: (meta ? meta.w : 300) * sz
    readonly property real ch: ((wid === "clock" ? ({ apilado: 250, analogico: 250, texto: 210 })[o("style", "normal")] : undefined) ?? (meta ? meta.h : 200)) * sz
    // letra del widget (clic derecho › Letra): la del sistema, clásica con serifas o monoespaciada
    readonly property string fontKey: o("font", "sistema")
    readonly property var fonts: ({ sistema: Theme.fontUi, redonda: Theme.fontRounded, geometrica: Theme.fontGeometric,
                                    clasica: Theme.fontSerif, mono: Theme.fontMono, mano: Theme.fontHand })
    readonly property string ff: fonts[fontKey] ?? Theme.fontUi
    readonly property bool noBg: o("bg", "vidrio") === "ninguno"

    WlrLayershell.namespace: "ranitax-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: wid === "tasks" || wid === "notes" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    // Mientras se arrastra, la capa ocupa toda la pantalla y la tarjeta se mueve dentro de ella.
    // Antes se movía la capa entera (margins) en cada movimiento del mouse: el compositor la
    // reubica un cuadro después y el puntero, medido contra esa ventana en movimiento, daba
    // saltos de ida y vuelta. Así el origen queda fijo y la tarjeta sigue al mouse sin temblar.
    property bool dragging: false
    property real dx: 0
    property real dy: 0
    readonly property real minY: Theme.barMargin + Theme.barHeight + Theme.space2
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    readonly property real px: Math.max(0, Math.min(sw - card.width, pos.x + dx))
    readonly property real py: Math.max(minY, Math.min(sh - card.height, pos.y + dy))
    anchors { top: true; left: true; right: dragging; bottom: dragging }
    margins.left: dragging ? 0 : px
    margins.top: dragging ? 0 : py
    color: "transparent"
    implicitWidth: cw
    implicitHeight: ch
    mask: Region { item: card }

    GlassPanel {
        id: card
        x: win.dragging ? win.px : 0
        y: win.dragging ? win.py : 0
        width: win.cw
        height: win.ch
        implicitWidth: 0; implicitHeight: 0
        radius: Theme.radiusLg
        // fondo: vidrio (normal), más oscuro para leer mejor, o casi invisible
        // «vidrio» = cristal ahumado: tinte gris neutro y bajo (el blur de Hyprland hace el resto),
        // no el azul marino casi negro de los paneles
        tint: ({ oscuro: Qt.alpha(Theme.glassBase, 0.85), sutil: Qt.alpha(Theme.glassBase, 0.12), ninguno: "transparent" })[win.o("bg", "vidrio")]
              ?? Theme.glassSmoke
        highlight: !win.noBg
        // el canto de luz se enciende al pasar el puntero
        // sin fondo, el borde solo aparece al pasar el puntero o arrastrar, para saber qué se mueve
        borderColor: cardHover.hovered || win.dragging ? Qt.rgba(1, 1, 1, Theme.isDark ? 0.42 : 0.85) : win.noBg ? "transparent" : Theme.smokeBorder
        HoverHandler { id: cardHover }
        // velo ahumado: brillo suave arriba que se apaga hacia abajo, en toda la tarjeta
        Rectangle {
            visible: win.o("bg", "vidrio") === "vidrio"
            x: 0; y: 0; width: card.width; height: card.height
            radius: card.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.10 : 0.22) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.03 : 0.08) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.015 : 0.04) }
            }
        }
        // se levanta un poco al arrastrar
        scale: win.dragging ? 1.03 : 1
        // Auto-ocultar: se desvanecen mientras el escritorio actual tiene ventanas
        readonly property bool hiddenByWindows: Prefs.autoHideWidgets && !win.dragging && (Hyprland.focusedWorkspace?.toplevels?.values?.length ?? 0) > 0
        opacity: hiddenByWindows ? 0 : win.dragging ? 0.92 : 1
        visible: opacity > 0
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // arrastre desde el fondo de la tarjeta (umbral de 6 px: un clic no lo mueve)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.dragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.OpenHandCursor : Qt.ArrowCursor)
            hoverEnabled: true
            // posición en pantalla = local + posición de la tarjeta + margen de la capa
            function g(m) { return Qt.point(m.x + card.x + win.margins.left, m.y + card.y + win.margins.top) }
            property point start
            onPressed: m => { if (m.button === Qt.LeftButton) start = g(m) }
            onPositionChanged: m => {
                if (!(m.buttons & Qt.LeftButton)) return
                const p = g(m)
                if (!win.dragging && Math.abs(p.x - start.x) + Math.abs(p.y - start.y) < 6) return
                win.dx = p.x - start.x; win.dy = p.y - start.y
                win.dragging = true
                Desk.drag = { id: win.wid, x: win.px, y: win.py, w: card.width, h: card.height }
            }
            onReleased: {
                if (win.dragging) {
                    let p = Prefs.snapGrid ? Desk.snap(win.px, win.py) : Qt.point(win.px, win.py)
                    p = Desk.freeSpot(win.wid, p.x, p.y, card.width, card.height, win.sw, win.sh)
                    Desk.move(win.wid, p.x, p.y)
                }
                win.dx = 0; win.dy = 0
                win.dragging = false
                Desk.drag = null
            }
            onCanceled: { win.dx = 0; win.dy = 0; win.dragging = false; Desk.drag = null }
            onClicked: m => { if (m.button === Qt.RightButton) { wmenu.at = Qt.point(m.x, m.y); wmenu.visible = true } }
        }

        Loader {
            // el contenido se agranda o achica con el tamaño elegido
            x: Theme.space6 * win.sz; y: Theme.space6 * win.sz
            width: win.cw / win.sz - Theme.space6 * 2
            height: win.ch / win.sz - Theme.space6 * 2
            scale: win.sz
            transformOrigin: Item.TopLeft
            sourceComponent: ({ clock: clockW, weather: weatherW, music: musicW, perf: perfW, calendar: calW,
                                notes: notesW, pomodoro: pomoW, tasks: tasksW })[win.wid] ?? null
        }
    }

    // ── Reloj ──
    Component {
        id: clockW
        Column {
            spacing: 2
            readonly property bool h12: win.o("h12", Prefs.clock12h)
            readonly property bool secs: win.o("seconds", false)
            Component.onCompleted: Clock.needSeconds = secs
            onSecsChanged: Clock.needSeconds = secs
            // estilo «Puntos» (inspirado en Nothing): dígitos de matriz 5×7, los puntos apagados se insinúan
            readonly property string st: win.o("style", "normal")
            readonly property bool dots: st === "puntos"
            Txt { font.family: win.ff; width: parent.width; visible: parent.st === "clasico" && win.o("date", true); text: Clock.longDate; color: Theme.textSecondary
                  font.pixelSize: Theme.bodySize + 1; font.weight: Font.Medium; elide: Text.ElideRight }
            // «Texto»: la hora en palabras, como se dice
            Txt {
                visible: parent.st === "texto"
                font.family: win.ff
                width: parent.width
                readonly property var hw: ["doce", "una", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once"]
                readonly property var mw: ({ 5: "cinco", 10: "diez", 15: "cuarto", 20: "veinte", 25: "veinticinco", 30: "media" })
                text: {
                    const n = Clock.now
                    let m = Math.round(n.getMinutes() / 5) * 5, h = n.getHours() + (m === 60 ? 1 : 0)
                    if (m === 60) m = 0
                    const menos = m > 30
                    const hh = (h + (menos ? 1 : 0)) % 12
                    const art = hh === 1 ? "la " : "las "
                    const tail = m === 0 ? " en punto" : menos ? " menos " + mw[60 - m] : " y " + mw[m]
                    return art + "<b>" + hw[hh] + "</b>" + tail
                }
                textFormat: Text.StyledText
                wrapMode: Text.WordWrap; maximumLineCount: 3
                font.pixelSize: 34; font.weight: Font.Normal; lineHeight: 0.95
            }
            // «Apilado»: horas sobre minutos, grandes y en bloque
            Column {
                visible: parent.st === "apilado"
                spacing: -14
                Repeater {
                    model: [parent.parent.h12 ? String(Clock.now.getHours() % 12 || 12).padStart(2, "0") : Qt.formatTime(Clock.now, "HH"), Qt.formatTime(Clock.now, "mm")]
                    Txt {
                        required property string modelData
                        required property int index
                        width: implicitWidth
                        text: modelData
                        font.family: win.ff
                        font.pixelSize: 68; font.weight: Font.Black; font.features: { "tnum": 1 }
                        color: index === 0 ? Theme.textPrimary : Theme.accentPurple
                    }
                }
            }
            // «Analógico»: esfera con marcas y agujas (rectángulos girados, sin Shapes)
            Item {
                visible: parent.st === "analogico"
                width: 132; height: 132
                readonly property date t: Clock.now
                Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.hoverTint; border.width: 1; border.color: Theme.borderSpecular }
                Repeater {
                    model: 12
                    Item {
                        required property int index
                        anchors.fill: parent
                        rotation: index * 30
                        Rectangle { x: parent.width / 2 - width / 2; y: 6; width: index % 3 === 0 ? 3 : 2; height: index % 3 === 0 ? 10 : 6; radius: 1
                                    color: index % 3 === 0 ? Theme.textPrimary : Theme.textSecondary }
                    }
                }
                Item { anchors.fill: parent; rotation: (parent.t.getHours() % 12) * 30 + parent.t.getMinutes() / 2
                    Rectangle { x: parent.width / 2 - 2.5; y: parent.height / 2 - 34; width: 5; height: 38; radius: 2.5; color: Theme.textPrimary } }
                Item { anchors.fill: parent; rotation: parent.t.getMinutes() * 6 + parent.t.getSeconds() / 10
                    Rectangle { x: parent.width / 2 - 1.5; y: parent.height / 2 - 52; width: 3; height: 56; radius: 1.5; color: Theme.textPrimary } }
                Item { anchors.fill: parent; visible: parent.parent.secs; rotation: parent.t.getSeconds() * 6
                    Rectangle { x: parent.width / 2 - 0.75; y: parent.height / 2 - 56; width: 1.5; height: 64; color: Theme.accentPurple } }
                Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: Theme.accentPurple }
            }
            Item { visible: parent.st === "analogico" || parent.st === "apilado"; width: 1; height: Theme.space2 }
            Row {
                visible: parent.dots
                spacing: 6
                readonly property string txt: Qt.formatTime(Clock.now, (parent.h12 ? "hh" : "HH") + ":mm" + (parent.secs ? ":ss" : ""))
                readonly property real dot: parent.secs ? 5 : 7
                Repeater {
                    model: parent.txt.split("")
                    Grid {
                        required property string modelData
                        readonly property var rows: ({
                            "0": ["01110","10001","10011","10101","11001","10001","01110"], "1": ["00100","01100","00100","00100","00100","00100","01110"],
                            "2": ["01110","10001","00001","00010","00100","01000","11111"], "3": ["11110","00001","00001","01110","00001","00001","11110"],
                            "4": ["00010","00110","01010","10010","11111","00010","00010"], "5": ["11111","10000","11110","00001","00001","10001","01110"],
                            "6": ["00110","01000","10000","11110","10001","10001","01110"], "7": ["11111","00001","00010","00100","01000","01000","01000"],
                            "8": ["01110","10001","10001","01110","10001","10001","01110"], "9": ["01110","10001","10001","01111","00001","00010","01100"],
                            ":": ["0","0","1","0","1","0","0"] })[modelData] ?? ["0","0","0","0","0","0","0"]
                        columns: rows[0].length
                        spacing: 2
                        Repeater {
                            model: parent.rows.join("").split("")
                            Rectangle {
                                required property string modelData
                                width: parent.parent.dot; height: width; radius: width / 2
                                color: modelData === "1" ? Theme.textPrimary : Qt.alpha(Theme.textPrimary, 0.08)
                            }
                        }
                    }
                }
            }
            Item { visible: parent.dots; width: 1; height: Theme.space2 }
            Txt { font.family: win.ff;
                visible: !["puntos", "apilado", "analogico", "texto"].includes(parent.st)
                width: parent.width
                text: { const n = Clock.now, f = parent.secs ? ":mm:ss" : ":mm"
                        return parent.h12 ? (n.getHours() % 12 || 12) + Qt.formatTime(n, f) + (n.getHours() < 12 ? " a. m." : " p. m.") : Qt.formatTime(n, "HH" + f) }
                font.pixelSize: (parent.secs || parent.h12 ? 52 : 64) + (parent.st === "fino" ? 8 : 0)
                font.weight: parent.st === "fino" ? Font.Thin : Font.DemiBold; font.features: { "tnum": 1 }
                elide: Text.ElideRight
            }
            Txt { font.family: win.ff; width: parent.width; visible: win.o("date", true) && parent.st !== "clasico"; text: Clock.longDate; font.pixelSize: Theme.bodySize + 3; font.weight: Font.Medium; elide: Text.ElideRight }
            Txt { font.family: win.ff;
                width: parent.width
                visible: win.o("weather", !Desk.widgets.some(w => w.id === "weather"))
                text: Weather.temp !== "" ? Weather.temp + " · " + Weather.desc : ""
                color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                Component.onCompleted: Weather.refresh()
            }
            // cuánto va del día, en una línea fina
            Item {
                width: parent.width; height: 3 + Theme.space2
                readonly property real p: (Clock.now.getHours() * 60 + Clock.now.getMinutes()) / 1440
                Rectangle { y: Theme.space2; width: parent.width; height: 3; radius: 1.5; color: Theme.hoverTint }
                Rectangle {
                    y: Theme.space2; width: Math.max(3, parent.width * parent.p); height: 3; radius: 1.5
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentPurple } GradientStop { position: 1; color: Theme.accentCyan } }
                }
            }
        }
    }
    // ── Clima ──
    Component {
        id: weatherW
        Item {
            Component.onCompleted: Weather.refresh()
            Row {
                spacing: Theme.space3
                Icon { themeName: Weather.icon; size: 40; color: Weather.tintFor(Weather.icon); tinted: color !== Theme.textPrimary }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Txt { font.family: win.ff; width: implicitWidth; text: Weather.temp || "—"; font.pixelSize: Theme.titleSize + 10; font.weight: Font.DemiBold }
                    Txt { font.family: win.ff; width: implicitWidth; visible: win.o("place", true); text: Weather.place; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                    Txt { font.family: win.ff; width: implicitWidth; visible: win.o("feels", true) && Weather.feels !== ""; text: "Sensación " + Weather.feels + (Weather.sunrise ? " · sol " + Weather.sunrise + "–" + Weather.sunset : ""); color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
            }
            // pronóstico de hoy, mañana y pasado (opción del widget)
            Row {
                anchors.bottom: parent.bottom
                width: parent.width
                visible: win.o("days", false) && Weather.days.length > 0
                Repeater {
                    model: Weather.days
                    Column {
                        required property var modelData
                        required property int index
                        width: parent.width / 3
                        spacing: 2
                        Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.day; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: modelData.icon; size: 18; color: Weather.tintFor(modelData.icon); tinted: color !== Theme.textPrimary }
                        Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.max + "° · " + modelData.min + "°"; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                        // barra de temperatura: el tramo del día dentro del rango de los tres días (frío cian → calor ámbar)
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width * 0.62; height: 4
                            readonly property real lo: Math.min.apply(null, Weather.days.map(d => +d.min))
                            readonly property real hi: Math.max.apply(null, Weather.days.map(d => +d.max))
                            readonly property real span: Math.max(1, hi - lo)
                            Rectangle { anchors.fill: parent; radius: 2; color: Theme.hoverTint }
                            Rectangle {
                                x: parent.width * (+modelData.min - parent.lo) / parent.span
                                width: Math.max(height, parent.width * (+modelData.max - +modelData.min) / parent.span)
                                height: parent.height; radius: 2
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentCyan } GradientStop { position: 1; color: Theme.warning } }
                            }
                            // hoy: punto blanco donde está la temperatura de ahora
                            Rectangle {
                                readonly property real now: parseInt(Weather.temp)
                                visible: index === 0 && !isNaN(now)
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                x: parent.width * Math.max(0, Math.min(1, (now - parent.lo) / parent.span)) - width / 2
                                color: "white"; border.width: 1; border.color: Theme.glassBase
                            }
                        }
                    }
                }
            }
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                visible: !(win.o("days", false) && Weather.days.length > 0)
                Txt { font.family: win.ff; width: parent.width; text: Weather.desc || "Sin datos del clima"; font.weight: Font.Medium }
                Txt { font.family: win.ff; width: parent.width; visible: win.o("range", true); text: Weather.range; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            }
        }
    }
    // ── Música ──
    Component {
        id: musicW
        Item {
            MediaCard { anchors.centerIn: parent; width: parent.width + Theme.space6 * 2 - 2; artSize: 56; color: "transparent"; border.width: 0 }
        }
    }
    // ── Rendimiento ──
    Component {
        id: perfW
        Column {
            // con tres barras (CPU, RAM, disco) el espaciado se ajusta para que «Encendido» no toque el borde
            spacing: perfRows.count > 2 ? Theme.space2 : Theme.space3
            Repeater {
                model: [
                    { t: "CPU", v: () => SystemStatus.cpu },
                    { t: "RAM", v: () => SystemStatus.ram, g: () => [SystemStatus.ramUsedGb, SystemStatus.ramTotalGb] },
                    { t: "Disco", v: () => SystemStatus.diskTotalGb > 0 ? SystemStatus.diskUsedGb / SystemStatus.diskTotalGb : 0, g: () => [SystemStatus.diskUsedGb, SystemStatus.diskTotalGb] }
                ].filter(m => win.o(m.t.toLowerCase(), true))
                id: perfRows
                Column {
                    required property var modelData
                    width: parent.width
                    spacing: 6
                    Row {
                        width: parent.width
                        Txt { font.family: win.ff; width: parent.width - pc.width; text: modelData.t; color: Theme.textSecondary; font.weight: Font.Medium }
                        Txt { font.family: win.ff; id: pc; width: implicitWidth; textFormat: Text.StyledText
                            text: (modelData.g && modelData.g()[1] > 0 ? "<font color='" + Theme.textSecondary + "'>" + modelData.g()[0].toFixed(1) + " de " + Math.round(modelData.g()[1]) + " GB · </font>" : "") + Math.round(modelData.v() * 100) + " %"; font.features: { "tnum": 1 } }
                    }
                    Rectangle {
                        width: parent.width; height: 8; radius: 4; color: Theme.hoverTint
                        Rectangle {
                            width: Math.max(8, parent.width * modelData.v()); height: 8; radius: 4
                            Behavior on width { NumberAnimation { duration: Motion.ambient } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                // sobre 85 % la barra pasa a naranja: se nota cuando algo está al límite
                                GradientStop { position: 0.0; color: modelData.v() > 0.85 ? Theme.warning : Theme.accentPurple }
                                GradientStop { position: 1.0; color: modelData.v() > 0.85 ? Theme.error : Theme.accentCyan }
                            }
                        }
                    }
                }
            }
            Txt { font.family: win.ff; width: parent.width; visible: win.o("temp", false) && SystemStatus.cpuTemp > 0; text: "Procesador a " + Math.round(SystemStatus.cpuTemp) + " °C"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
            Txt { font.family: win.ff; width: parent.width; visible: win.o("uptime", true); text: "Encendido " + SystemStatus.uptimeText(); color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }
    }
    // ── Calendario ──
    Component {
        id: calW
        Column {
            id: cal
            spacing: Theme.space2
            readonly property date now: Clock.now
            property int shift: 0                      // meses hacia adelante o atrás (flechas)
            readonly property date shown: new Date(now.getFullYear(), now.getMonth() + shift, 1)
            readonly property bool thisMonth: shift === 0
            readonly property var cells: {
                const y = shown.getFullYear(), m = shown.getMonth()
                const first = win.o("sunday", false) ? new Date(y, m, 1).getDay() : (new Date(y, m, 1).getDay() + 6) % 7
                const days = new Date(y, m + 1, 0).getDate()
                const out = []
                for (let i = 0; i < 42; i++) { const d = i - first + 1; out.push(d >= 1 && d <= days ? d : 0) }
                return out
            }
            Item {
                width: parent.width; height: 28
                Txt { font.family: win.ff;
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 96 - (cal.thisMonth ? 0 : 52)
                    text: { const s = cal.shown.toLocaleDateString(Qt.locale("es_ES"), "MMMM yyyy"); return s.charAt(0).toUpperCase() + s.slice(1) }
                    font.weight: Font.DemiBold; elide: Text.ElideRight
                    TapHandler { onTapped: cal.shift = 0 }       // clic en el mes: vuelve a hoy
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: Theme.space1
                    // fuera del mes actual aparece «Hoy» para volver de un clic
                    Rectangle {
                        visible: !cal.thisMonth
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48; height: 24; radius: 12
                        color: hoyHover.hovered ? Qt.lighter(Theme.accentPurple, 1.15) : Theme.accentPurple
                        Txt { font.family: win.ff; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: "Hoy"; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        HoverHandler { id: hoyHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: cal.shift = 0 }
                    }
                    IslandButton { width: 28; height: 28; padding: 7; onClicked: cal.shift--; Icon { themeName: "go-previous-symbolic"; size: 14 } }
                    IslandButton { width: 28; height: 28; padding: 7; onClicked: cal.shift++; Icon { themeName: "go-next-symbolic"; size: 14 } }
                }
            }
            Grid {
                id: g
                columns: 7
                width: parent.width
                readonly property real cw: width / 7
                Repeater {
                    model: win.o("sunday", false) ? ["D", "L", "M", "X", "J", "V", "S"] : ["L", "M", "X", "J", "V", "S", "D"]
                    Txt { font.family: win.ff; required property string modelData; width: g.cw; height: 24; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
                Repeater {
                    model: cal.cells
                    Item {
                        required property int modelData
                        required property int index
                        // sábado y domingo más tenues (columnas 5 y 6, o 0 y 6 si la semana parte en domingo)
                        readonly property bool weekend: win.o("sunday", false) ? (index % 7 === 0 || index % 7 === 6) : (index % 7 >= 5)
                        // días ya pasados más apagados: se ve de un vistazo cuánto mes queda
                        readonly property bool past: cal.shift < 0 || (cal.thisMonth && modelData > 0 && modelData < cal.now.getDate())
                        opacity: past ? 0.4 : 1
                        width: g.cw; height: 30
                        Rectangle {
                            anchors.centerIn: parent; width: 26; height: 26; radius: 13
                            visible: cal.thisMonth && modelData === cal.now.getDate()
                            color: Theme.accentPurple
                        }
                        Txt { font.family: win.ff;
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: modelData > 0 ? modelData : ""
                            font.pixelSize: Theme.labelSize + 1
                            color: cal.thisMonth && modelData === cal.now.getDate() ? "white" : parent.weekend ? Theme.textSecondary : Theme.textPrimary
                        }
                    }
                }
            }
        }
    }
    // ── Notas ──
    Component {
        id: notesW
        Column {
            spacing: Theme.space2
            Row {
                width: parent.width
                Txt { font.family: win.ff; width: parent.width - 12; text: "Nota"; font.weight: Font.DemiBold }
                Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter
                            color: ({ morado: Theme.accentPurple, cian: Theme.accentCyan })[win.o("color", "amarillo")] ?? Theme.warning }
            }
            TextEdit {
                width: parent.width
                height: 150
                text: Desk.notes
                wrapMode: TextEdit.Wrap
                color: Theme.textPrimary
                selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                font.family: win.ff
                font.pixelSize: win.o("big", false) ? Theme.bodySize + 4 : Theme.bodySize
                onTextChanged: if (text !== Desk.notes) Desk.setNotes(text)
                // texto guía arriba, donde empieza a escribirse, con un lápiz
                Row {
                    visible: parent.text === "" && !parent.activeFocus
                    spacing: Theme.space2
                    opacity: 0.8
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "document-edit-symbolic"; size: 14 }
                    Txt { font.family: win.ff; width: implicitWidth; text: "Escribe una nota…"; color: Theme.textSecondary }
                }
                // contador discreto de palabras abajo a la derecha
                Txt { font.family: win.ff;
                    anchors.right: parent.right; anchors.bottom: parent.bottom
                    width: implicitWidth
                    readonly property int words: parent.text.trim() === "" ? 0 : parent.text.trim().split(/\s+/).length
                    visible: words > 0
                    text: words === 1 ? "1 palabra" : words + " palabras"
                    color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1; opacity: 0.7
                }
            }
        }
    }
    // ── Pomodoro (Frame 25) ──
    Component {
        id: pomoW
        Column {
            Component.onCompleted: Focus.setDurations(win.o("focus", 25), win.o("break", 5))
            spacing: Theme.space4
            Txt { font.family: win.ff; width: parent.width; text: "Pomodoro"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
            Rectangle {
                width: modes.implicitWidth + 6; height: 30; radius: 15
                color: Theme.hoverTint
                border.width: 1; border.color: Theme.borderSpecular
                Row {
                    id: modes
                    anchors.centerIn: parent
                    Repeater {
                        model: ["Enfoque", "Descanso"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool on: Focus.onBreak === (index === 1)
                            width: ml.implicitWidth + Theme.space4 * 2; height: 24; radius: 12
                            color: on ? Theme.accentPurple : "transparent"
                            Txt { font.family: win.ff; id: ml; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium; color: parent.on ? "white" : Theme.textSecondary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Focus.setMode(index === 1) }
                        }
                    }
                }
            }
            Item {
                width: parent.width; height: 150
                Canvas {
                    id: pr
                    anchors.centerIn: parent
                    width: 150; height: 150
                    property real p: Focus.progress
                    onPChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset()
                        const c = width / 2, r = c - 6
                        ctx.lineWidth = 8; ctx.lineCap = "round"
                        ctx.strokeStyle = Theme.hoverTint
                        ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
                        const g = ctx.createLinearGradient(0, 0, width, height)
                        g.addColorStop(0, Theme.accentPurple); g.addColorStop(1, Theme.accentCyan)
                        ctx.strokeStyle = g
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.001, 1 - p)); ctx.stroke()
                    }
                }
                Column {
                    anchors.centerIn: parent
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Focus.text; font.family: win.fontKey === "sistema" ? Theme.fontMono : win.ff; font.pixelSize: 34 }
                    Txt { font.family: win.ff; anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Focus.running ? "Termina a las " + Qt.formatTime(new Date(Date.now() + Focus.left * 1000), "HH:mm") : "Sesión " + Focus.session + " de 4"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                    // puntos del ciclo: hechas llenas, la actual con anillo, las que faltan tenues
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: Theme.space1
                        spacing: 6
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                readonly property bool done: index < Focus.session - 1
                                readonly property bool cur: index === Focus.session - 1
                                width: 7; height: 7; radius: 3.5
                                color: done ? Theme.accentPurple : cur ? "transparent" : Theme.hoverTint
                                border.width: cur ? 1.5 : 0
                                border.color: Theme.accentPurple
                            }
                        }
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space3
                GlassButton { accent: true; width: 150; themeIcon: Focus.running ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; text: Focus.running ? "Pausar" : "Iniciar"; onClicked: Focus.toggle() }
                GlassButton { themeIcon: "view-refresh-symbolic"; onClicked: Focus.reset() }
            }
        }
    }
    // ── Tareas (Frame 25) ──
    Component {
        id: tasksW
        Item {
            Column {
                id: head
                width: parent.width
                Txt { font.family: win.ff; width: parent.width; text: "Tareas"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
                Row {
                    width: parent.width
                    Txt { font.family: win.ff; width: parent.width - clr.width; readonly property int pend: Desk.tasks.filter(t => !t.done).length; text: Desk.tasks.length === 0 ? "Lista vacía" : pend === 0 ? "Todo listo" : pend === 1 ? "1 pendiente" : pend + " pendientes"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    Txt { font.family: win.ff;
                        id: clr
                        visible: Desk.tasks.some(t => t.done)
                        width: visible ? 96 : 0
                        horizontalAlignment: Text.AlignRight
                        text: "Borrar hechas"; color: Theme.accentPurple; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                        TapHandler { cursorShape: Qt.PointingHandCursor; onTapped: Desk.clearDone() }
                    }
                }
                // barra de avance: cuánto de la lista ya está hecho
                Item { width: 1; height: Theme.space2; visible: Desk.tasks.length > 0 }
                Rectangle {
                    visible: Desk.tasks.length > 0
                    width: parent.width; height: 4; radius: 2
                    color: Theme.hoverTint
                    Rectangle {
                        readonly property real done: Desk.tasks.length ? Desk.tasks.filter(t => t.done).length / Desk.tasks.length : 0
                        width: parent.width * done; height: parent.height; radius: 2
                        color: done === 1 ? Theme.success : Theme.accentPurple
                        Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                    }
                }
            }
            ListView {
                anchors { top: head.bottom; topMargin: Theme.space3; bottom: input.top; bottomMargin: Theme.space3 }
                width: parent.width
                clip: true
                spacing: Theme.space2
                model: Desk.tasks
                // estado vacío: ícono y mensaje centrados en vez de un hueco
                Column {
                    visible: Desk.tasks.length === 0
                    anchors.centerIn: parent
                    width: parent.width
                    spacing: Theme.space2
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "checkbox-checked-symbolic"; size: 32; opacity: 0.5 }
                    Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Nada pendiente"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Anota lo que tengas que hacer abajo"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                }
                delegate: Rectangle {
                    id: tk
                    visible: !(win.o("hideDone", false) && modelData.done)
                    height: visible ? 40 : -ListView.view.spacing
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    radius: Theme.radiusXs + 2
                    color: Theme.hoverTint
                    border.width: 1; border.color: Theme.borderSpecular
                    Rectangle {
                        id: box
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18; radius: 5
                        color: tk.modelData.done ? Theme.accentPurple : "transparent"
                        border.width: tk.modelData.done ? 0 : 1.5
                        border.color: Theme.textSecondary
                        Icon { anchors.centerIn: parent; visible: tk.modelData.done; themeName: "object-select-symbolic"; size: 12; color: "white" }
                    }
                    Txt { font.family: win.ff;
                        anchors { left: box.right; leftMargin: Theme.space3; right: del.left; verticalCenter: parent.verticalCenter }
                        text: tk.modelData.text
                        font.strikeout: tk.modelData.done
                        color: tk.modelData.done ? Theme.textSecondary : Theme.textPrimary
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Desk.toggleTask(tk.index) }
                    IslandButton { id: del; width: 28; height: 28; padding: 7; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        onClicked: Desk.removeTask(tk.index); Icon { name: "close"; size: 12; color: Theme.textSecondary } }
                }
            }
            Rectangle {
                id: input
                anchors.bottom: parent.bottom
                width: parent.width; height: 40
                radius: Theme.radiusXs + 2
                color: Theme.hoverTint
                border.width: 1; border.color: ti.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
                Txt { font.family: win.ff; id: plus; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "+"; color: Theme.accentPurple; font.pixelSize: Theme.bodySize + 4 }
                TextInput {
                    id: ti
                    anchors { left: plus.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    color: Theme.textPrimary
                    font.family: win.ff; font.pixelSize: Theme.bodySize
                    clip: true
                    onAccepted: { Desk.addTask(text); text = "" }
                    Txt { font.family: win.ff; anchors.fill: parent; visible: ti.text === ""; text: "Escribe una tarea, Enter"; color: Theme.textSecondary }
                }
            }
        }
    }

    // clic derecho: opciones del widget y «Quitar del escritorio»
    readonly property var spec: {
        const yn = [[true, "Sí"], [false, "No"]]
        const per = {
            clock: [{ k: "style", t: "Estilo", tiles: true, d: "normal",
                      c: [["clasico", "Clásico", "<span style='font-size:9px'>mié</span><br>12:00"], ["normal", "Normal", "12:00<br><span style='font-size:9px'>mié</span>"],
                          ["fino", "Fino", "12:00", Font.Thin], ["apilado", "Apilado", "12<br>00", Font.Black], ["texto", "Texto", "las<br>doce", Font.Bold],
                          ["analogico", "Analógico", "", 0, "preferences-system-time-symbolic"], ["puntos", "Puntos", "", 0, "view-app-grid-symbolic"]] }, { k: "h12", t: "Formato", c: [[false, "24 h"], [true, "12 h"]], d: Prefs.clock12h }, { k: "seconds", t: "Segundos", c: yn, d: false },
                    { k: "date", t: "Fecha", c: yn, d: true }, { k: "weather", t: "Clima", c: yn, d: !Desk.widgets.some(w => w.id === "weather") }],
            weather: [{ k: "place", t: "Ciudad", c: yn, d: true }, { k: "range", t: "Máx. y mín.", c: yn, d: true }, { k: "days", t: "Próximos días", c: yn, d: false }, { k: "feels", t: "Sensación y sol", c: yn, d: true }],
            perf: [{ k: "cpu", t: "CPU", c: yn, d: true }, { k: "ram", t: "RAM", c: yn, d: true }, { k: "disco", t: "Disco", c: yn, d: true },
                   { k: "temp", t: "Temperatura", c: yn, d: false }, { k: "uptime", t: "Encendido", c: yn, d: true }],
            calendar: [{ k: "sunday", t: "Semana desde", c: [[false, "Lunes"], [true, "Domingo"]], d: false }],
            notes: [{ k: "color", t: "Color", c: [["amarillo", "Amarillo"], ["morado", "Morado"], ["cian", "Cian"]], d: "amarillo" },
                    { k: "big", t: "Letra", c: [[false, "Normal"], [true, "Grande"]], d: false }],
            pomodoro: [{ k: "focus", t: "Enfoque", c: [[25, "25 min"], [45, "45 min"], [50, "50 min"]], d: 25, then: v => Focus.setDurations(v, win.o("break", 5)) },
                       { k: "break", t: "Descanso", c: [[5, "5 min"], [10, "10 min"], [15, "15 min"]], d: 5, then: v => Focus.setDurations(win.o("focus", 25), v) }],
            tasks: [{ k: "hideDone", t: "Hechas", c: [[false, "Mostrar"], [true, "Ocultar"]], d: false }]
        }
        return (per[wid] || []).concat([
            { k: "size", t: "Tamaño", c: [["chico", "Chico"], ["normal", "Normal"], ["grande", "Grande"]], d: "normal" },
            { k: "font", t: "Letra", tiles: true, d: "sistema",
              c: [["sistema", "Sistema", "12", Font.DemiBold, "", Theme.fontUi], ["redonda", "Redonda", "12", Font.Bold, "", Theme.fontRounded],
                  ["geometrica", "Geométrica", "12", Font.Bold, "", Theme.fontGeometric], ["clasica", "Clásica", "12", Font.DemiBold, "", Theme.fontSerif],
                  ["mono", "Mono", "12", Font.DemiBold, "", Theme.fontMono], ["mano", "A mano", "12", Font.Bold, "", Theme.fontHand]] },
            { k: "bg", t: "Fondo", c: [["vidrio", "Vidrio"], ["oscuro", "Oscuro"], ["sutil", "Sutil"], ["ninguno", "Ninguno"]], d: "vidrio" }])
    }
    PopupWindow {
        id: wmenu
        property point at: Qt.point(0, 0)
        anchor.window: win
        grabFocus: true          // un clic afuera o Esc lo cierran
        anchor.rect.x: at.x
        anchor.rect.y: at.y
        implicitWidth: 340
        implicitHeight: mcol.implicitHeight + Theme.space3 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent
            elevated: true
            tint: Theme.menuSmoke
            radius: Theme.radiusLg
            Column {
                id: mcol
                x: Theme.space3; y: Theme.space3; width: parent.width - Theme.space3 * 2
                spacing: Theme.space2
                Txt { width: parent.width; text: (win.meta ? win.meta.name : "Widget") + " · opciones"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Repeater {
                    model: win.spec
                    Item {
                        id: optRow
                        required property var modelData
                        readonly property var cur: win.o(modelData.k, modelData.d)
                        readonly property bool tiles: !!modelData.tiles
                        width: mcol.width; height: tiles ? 22 + tileFlow.implicitHeight + Theme.space2 : Math.max(36, chips.implicitHeight + Theme.space2)
                        Txt { width: 96; y: 18 - height / 2; text: optRow.modelData.t; color: Theme.textSecondary; elide: Text.ElideRight }
                        // estilos y letras: mosaicos con una muestra, como un selector de esferas
                        Flow {
                            id: tileFlow
                            visible: optRow.tiles
                            y: 26; width: parent.width; spacing: Theme.space2
                            Repeater {
                                model: optRow.tiles ? optRow.modelData.c : []
                                Column {
                                    id: tile
                                    required property var modelData
                                    readonly property bool on: optRow.cur === modelData[0]
                                    width: 70; spacing: 2
                                    Rectangle {
                                        width: 70; height: 52; radius: Theme.radiusMd
                                        color: tile.on ? Theme.accentPurple : th.hovered ? Theme.hoverTint : Qt.rgba(1, 1, 1, 0.05)
                                        border.width: tile.on ? 0 : 1; border.color: Theme.borderSpecular
                                        Txt {
                                            visible: !tile.modelData[4]
                                            anchors.centerIn: parent; width: parent.width - 8
                                            horizontalAlignment: Text.AlignHCenter
                                            textFormat: Text.StyledText; maximumLineCount: 2; lineHeight: 0.85
                                            text: tile.modelData[2]
                                            font.family: tile.modelData[5] || win.ff
                                            font.pixelSize: tile.modelData[2].indexOf("<br>") >= 0 ? 14 : 18
                                            font.weight: tile.modelData[3] || Font.DemiBold
                                            color: tile.on ? "white" : Theme.textPrimary
                                        }
                                        Icon { visible: !!tile.modelData[4]; anchors.centerIn: parent; size: 24; themeName: tile.modelData[4] || ""; color: tile.on ? "white" : Theme.textPrimary }
                                        HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: Desk.setOpt(win.wid, optRow.modelData.k, tile.modelData[0]) }
                                    }
                                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: tile.modelData[1]; font.pixelSize: Theme.labelSize; color: tile.on ? Theme.textPrimary : Theme.textSecondary; elide: Text.ElideRight }
                                }
                            }
                        }
                        // las opciones bajan a otra línea si no caben (p. ej. los cinco estilos del reloj)
                        Flow {
                            id: chips
                            visible: !optRow.tiles
                            x: 100; y: 4; width: parent.width - 100; spacing: Theme.space1
                            Repeater {
                                model: optRow.tiles ? [] : optRow.modelData.c
                                Rectangle {
                                    required property var modelData
                                    readonly property bool on: optRow.cur === modelData[0]
                                    width: Math.max(52, cl.implicitWidth + Theme.space3 * 2); height: 28; radius: 14
                                    color: on ? Theme.accentPurple : ch.hovered ? Theme.hoverTint : "transparent"
                                    border.width: on ? 0 : 1; border.color: Theme.borderSpecular
                                    Txt { id: cl; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: parent.on ? "white" : Theme.textPrimary }
                                    HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: { Desk.setOpt(win.wid, optRow.modelData.k, parent.modelData[0]); if (optRow.modelData.then) optRow.modelData.then(parent.modelData[0]) } }
                                }
                            }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.borderSpecular }
                Rectangle {
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: qh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "list-remove-symbolic"; size: 16; color: Theme.error }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 200; text: "Quitar del escritorio"; color: Theme.error; elide: Text.ElideRight }
                    }
                    HoverHandler { id: qh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.toggle(win.wid) } }
                }
            }
        }
    }
}
