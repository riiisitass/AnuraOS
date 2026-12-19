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
    // la música en estilo «Portada» es una tarjeta alta con la carátula grande
    readonly property bool cover: wid === "music" && o("style", "tarjeta") === "portada"
    // «Letras»: la canción con su letra sincronizada (línea anterior, actual y siguiente)
    readonly property bool lyricsView: wid === "music" && o("style", "tarjeta") === "letras"
    readonly property real cw: (cover ? 300 : lyricsView ? 400 : (meta ? meta.w : 300)) * sz
    readonly property real ch: cover ? 410 * sz : lyricsView ? 300 * sz : ((wid === "clock" ? ({ apilado: 250, analogico: 250, texto: 210 })[o("style", "normal")] : undefined)
        ?? (wid === "perf" ? perfH : undefined) ?? (meta ? meta.h : 200)) * sz
    // Rendimiento crece con las filas que se muestran (GPU) y sus mini gráficas
    readonly property real perfH: {
        const gpu = o("gpu", false) && SystemStatus.hasGpu
        const lines = (o("cpu", true) ? 1 : 0) + (o("ram", true) ? 1 : 0) + (gpu ? 1 : 0)
        return 170 + (gpu ? 38 : 0) + (o("graficas", true) ? lines * 24 : 0) + (o("temp", false) ? 18 : 0)
    }
    // letra del widget (clic derecho › Letra): la del sistema, clásica con serifas o monoespaciada
    readonly property string fontKey: o("font", "sistema")
    readonly property string ff: Desk.fontFamily(fontKey)
    readonly property bool noBg: Desk.bgOf(wid) === "ninguno"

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
    mask: Region { item: Desk.clean ? null : card }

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
        tint: Desk.cardTint(win.wid)
        Behavior on tint { ColorAnimation { duration: Motion.fast } }
        highlight: !win.noBg
        veil: Desk.bgOf(win.wid) === "vidrio" || Desk.bgOf(win.wid) === "color"
        // el canto de luz se enciende al pasar el puntero
        // sin fondo, el borde solo aparece al pasar el puntero o arrastrar, para saber qué se mueve
        borderColor: cardHover.hovered || win.dragging ? Qt.rgba(1, 1, 1, Theme.isDark ? 0.42 : 0.85) : win.noBg ? "transparent" : Theme.smokeBorder
        HoverHandler { id: cardHover }
        // se levanta un poco al arrastrar
        scale: Desk.clean ? 0.96 : win.dragging ? 1.03 : 1
        // Auto-ocultar: se desvanecen mientras el escritorio actual tiene ventanas
        readonly property bool hiddenByWindows: Prefs.autoHideWidgets && !win.dragging && (Hyprland.focusedWorkspace?.toplevels?.values?.length ?? 0) > 0
        opacity: hiddenByWindows || Desk.clean ? 0 : win.dragging ? 0.92 : 1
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
                Desk.drag = { id: win.wid, x: win.px, y: win.py, w: card.width, h: card.height, ox: card.x, oy: card.y }
            }
            onReleased: {
                if (win.dragging) {
                    let p = Prefs.snapGrid ? Desk.snap(win.px, win.py) : Desk.alignTo(win.wid, win.px, win.py)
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
            // se arma sin frenar el arranque del escritorio: cada widget aparece cuando está listo
            asynchronous: true
            sourceComponent: ({ clock: clockW, weather: weatherW, music: musicW, perf: perfW, calendar: calW,
                                notes: notesW, pomodoro: pomoW, tasks: tasksW })[win.wid] ?? null
        }
    }

    // ── Reloj ── (la esfera está en components/ClockFace.qml)
    Component {
        id: clockW
        ClockFace {
            st: win.o("style", "normal")
            fontFamily: win.ff
            h12: win.o("h12", Prefs.clock12h)
            secs: win.o("seconds", false)
            showDate: win.o("date", true)
            showWeather: win.o("weather", !Desk.widgets.some(w => w.id === "weather"))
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
                    Txt { font.family: win.ff; width: implicitWidth; text: Weather.temp || "—"; font.pixelSize: Theme.titleSize + 10; font.weight: Font.DemiBold; style: win.noBg ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.45) }
                    Txt { font.family: win.ff; width: implicitWidth; visible: win.o("place", true); text: Weather.place; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; style: win.noBg ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.45) }
                    Txt { font.family: win.ff; width: implicitWidth; visible: win.o("feels", true) && Weather.feels !== ""; text: "Sensación " + Weather.feels + (Weather.sunrise ? " · sol " + Weather.sunrise + "–" + Weather.sunset : ""); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; style: win.noBg ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.45) }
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
            MediaCard { visible: !win.cover && !win.lyricsView; anchors.centerIn: parent; width: parent.width + Theme.space6 * 2 - 2; artSize: 56; color: "transparent"; border.width: 0 }
            // «Letras»: cabecera con carátula chica y, debajo, la letra que avanza con la canción
            Item {
                visible: win.lyricsView
                width: parent.width; height: parent.height
                // mientras está a la vista pide las letras (y la posición más seguido)
                property bool counted: false
                readonly property bool want: win.lyricsView
                function sync() { if (want !== counted) { counted = want; Media.lyricsUsers += want ? 1 : -1 } }
                onWantChanged: sync()
                Component.onCompleted: sync()
                Component.onDestruction: if (counted) Media.lyricsUsers--
                Row {
                    id: lyHead
                    width: parent.width; spacing: Theme.space3
                    Rectangle {
                        width: 48; height: 48; radius: Theme.radiusSm; clip: true
                        color: Qt.alpha(Theme.accentPurple, 0.4)
                        Image { anchors.fill: parent; visible: !!Media.art; source: Media.art; sourceSize.width: 128; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Icon { visible: !Media.art; anchors.centerIn: parent; themeName: "audio-x-generic-symbolic"; size: 22; color: "white" }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 48 - 36 - Theme.space3 * 2
                        Txt { font.family: win.ff; width: parent.width; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Txt { font.family: win.ff; width: parent.width; text: Media.artist; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36; height: 36; radius: 18; color: Theme.textPrimary
                        Icon { anchors.centerIn: parent; themeName: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; size: 16; color: Theme.glassBase }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Media.toggle() }
                    }
                }
                Column {
                    anchors { top: lyHead.bottom; topMargin: Theme.space4; left: parent.left; right: parent.right; bottom: lyBar.top; bottomMargin: Theme.space3 }
                    spacing: Theme.space2
                    readonly property bool synced: Media.lyrics.length > 0 && Media.lyrics[0].t >= 0
                    // sin letras: un aviso; sin sincronizar: las primeras líneas
                    Txt {
                        visible: Media.lyricsState !== "ok"
                        width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                        font.family: win.ff
                        text: !Media.active ? "Pon música para ver su letra aquí"
                            : Media.lyricsState === "buscando" ? "Buscando la letra…"
                            : "No encontramos la letra de esta canción"
                        color: Theme.textSecondary
                    }
                    Repeater {
                        model: Media.lyricsState === "ok" ? [-1, 0, 1, 2] : []
                        Txt {
                            required property int modelData
                            readonly property bool now: modelData === 0
                            width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: now ? 2 : 1; elide: Text.ElideRight
                            font.family: win.ff
                            text: parent.synced ? (Media.lyricIndex < 0 && now ? "…" : Media.lyricAt(modelData)) : (Media.lyrics[modelData + 1]?.s ?? "")
                            font.pixelSize: now ? Theme.bodySize + 5 : Theme.bodySize
                            font.weight: now ? Font.Bold : Font.Normal
                            color: now ? Theme.textPrimary : Theme.textSecondary
                            opacity: now ? 1 : modelData < 0 ? 0.45 : modelData === 1 ? 0.7 : 0.35   // se desvanecen hacia los bordes
                            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        }
                    }
                }
                Rectangle {
                    id: lyBar
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 3; radius: 1.5; color: Theme.hoverTint
                    Rectangle { width: parent.width * Media.progress; height: parent.height; radius: 1.5; color: Theme.textPrimary }
                }
            }
            // halo con los colores de la carátula detrás de la portada: la imagen a 6×6 px agrandada
            // ya se ve difusa, sin efectos de GPU
            Image {
                visible: win.cover && !!Media.art
                x: -Theme.space6; y: -Theme.space6
                width: parent.width + Theme.space6 * 2; height: width
                source: visible ? Media.art : ""
                sourceSize: Qt.size(6, 6)
                fillMode: Image.Stretch; smooth: true; asynchronous: true
                opacity: 0.5
            }
            // «Portada»: la carátula ocupa casi toda la tarjeta, con título y controles abajo
            Column {
                visible: win.cover
                width: parent.width; spacing: Theme.space2
                Rectangle {
                    width: parent.width; height: width; radius: Theme.radiusMd; clip: true
                    color: Theme.hoverTint
                    gradient: Media.art ? null : noArt
                    Gradient { id: noArt
                        GradientStop { position: 0; color: Qt.alpha(Theme.accentPurple, 0.55) }
                        GradientStop { position: 1; color: Qt.alpha(Theme.accentCyan, 0.35) } }
                    Image {
                        anchors.fill: parent; visible: !!Media.art
                        source: Media.art; sourceSize.width: 512; fillMode: Image.PreserveAspectCrop; asynchronous: true
                    }
                    Icon { visible: !Media.art; anchors.centerIn: parent; themeName: "audio-x-generic-symbolic"; size: 72; color: "white" }
                    // barras que «bailan» mientras suena
                    Row {
                        visible: Media.playing
                        anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                        spacing: 3
                        Repeater {
                            model: 4
                            Rectangle {
                                required property int index
                                anchors.bottom: parent.bottom
                                width: 4; radius: 2; color: "white"
                                height: 6
                                SequentialAnimation on height {
                                    running: Media.playing; loops: Animation.Infinite
                                    NumberAnimation { to: 16 - index * 2; duration: 260 + index * 70; easing.type: Easing.InOutQuad }
                                    NumberAnimation { to: 5; duration: 260 + index * 70; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }
                }
                Txt { font.family: win.ff; width: parent.width; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
                Txt { font.family: win.ff; width: parent.width; text: Media.artist; color: Theme.textSecondary; elide: Text.ElideRight }
                Rectangle {
                    width: parent.width; height: 3; radius: 1.5; color: Theme.hoverTint
                    Rectangle { width: parent.width * Media.progress; height: parent.height; radius: 1.5; color: Theme.textPrimary }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space6
                    Repeater {
                        model: [["media-skip-backward-symbolic", () => Media.previous()],
                                [Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic", () => Media.toggle()],
                                ["media-skip-forward-symbolic", () => Media.next()]]
                        Rectangle {
                            required property var modelData
                            required property int index
                            width: 36; height: 36; radius: 18
                            color: index === 1 ? Theme.textPrimary : mh.hovered ? Theme.hoverTint : "transparent"
                            Icon { anchors.centerIn: parent; themeName: parent.modelData[0]; size: 18; color: parent.index === 1 ? Theme.glassBase : Theme.textPrimary }
                            HoverHandler { id: mh; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: parent.modelData[1]() }
                        }
                    }
                }
            }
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
                    { t: "CPU", v: () => SystemStatus.cpu, h: () => SystemStatus.cpuHistory },
                    { t: "RAM", v: () => SystemStatus.ram, g: () => [SystemStatus.ramUsedGb, SystemStatus.ramTotalGb], h: () => SystemStatus.ramHistory },
                    { t: "GPU", v: () => SystemStatus.gpu, h: () => SystemStatus.gpuHistory, gpu: true },
                    { t: "Disco", v: () => SystemStatus.diskTotalGb > 0 ? SystemStatus.diskUsedGb / SystemStatus.diskTotalGb : 0, g: () => [SystemStatus.diskUsedGb, SystemStatus.diskTotalGb] }
                ].filter(m => win.o(m.t.toLowerCase(), !m.gpu) && (!m.gpu || SystemStatus.hasGpu))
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
                    // mini gráfica del último minuto y medio (CPU, RAM y GPU): línea con relleno tenue
                    Canvas {
                        visible: !!modelData.h && win.o("graficas", true)
                        width: parent.width; height: visible ? 18 : 0
                        readonly property var pts: modelData.h ? modelData.h() : []
                        onPtsChanged: if (visible) requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            const p = pts; if (p.length < 2) return
                            const n = 39, xy = i => [i / n * width, height - 1 - p[i] * (height - 2)]
                            c.beginPath(); c.moveTo(0, height)
                            p.forEach((v, i) => { const q = xy(i); c.lineTo(q[0], q[1]) })
                            c.lineTo((p.length - 1) / n * width, height); c.closePath()
                            c.fillStyle = Qt.alpha(Theme.accentPurple, 0.16); c.fill()
                            c.beginPath()
                            p.forEach((v, i) => { const q = xy(i); i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1]) })
                            c.strokeStyle = Theme.accentPurple; c.lineWidth = 1.5; c.lineJoin = "round"; c.stroke()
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
                border.width: 1; border.color: Theme.innerBorder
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
                    property bool brk: Focus.onBreak
                    onPChanged: requestPaint()
                    onBrkChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset()
                        const c = width / 2, r = c - 6
                        ctx.lineWidth = 8; ctx.lineCap = "round"
                        ctx.strokeStyle = Theme.hoverTint
                        ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
                        const g = ctx.createLinearGradient(0, 0, width, height)
                        // en descanso el aro pasa a verde-cian
                        g.addColorStop(0, brk ? Theme.success : Theme.accentPurple); g.addColorStop(1, Theme.accentCyan)
                        ctx.strokeStyle = g
                        const end = -Math.PI / 2 + Math.PI * 2 * Math.max(0.001, 1 - p)
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, end); ctx.stroke()
                        // punta luminosa al final del arco
                        const ex = c + r * Math.cos(end), ey = c + r * Math.sin(end)
                        const glow = ctx.createRadialGradient(ex, ey, 0, ex, ey, 12)
                        glow.addColorStop(0, Theme.textPrimary); glow.addColorStop(0.35, Theme.accentCyan); glow.addColorStop(1, "transparent")
                        ctx.fillStyle = glow
                        ctx.beginPath(); ctx.arc(ex, ey, 12, 0, Math.PI * 2); ctx.fill()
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
                Txt { font.family: win.ff; width: parent.width; text: "Tareas"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold; style: win.noBg ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.45) }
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
                    border.width: 1; border.color: Theme.innerBorder
                    Rectangle {
                        id: box
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18; radius: 5
                        color: "transparent"
                        gradient: tk.modelData.done || tk.marking ? doneGrad : null
                        Gradient { id: doneGrad; orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.accentPurple }
                            GradientStop { position: 1; color: Theme.accentCyan } }
                        border.width: tk.modelData.done || tk.marking ? 0 : 1.5
                        border.color: Theme.textSecondary
                        Icon { anchors.centerIn: parent; visible: tk.modelData.done; themeName: "object-select-symbolic"; size: 12; color: "white" }
                    }
                    Txt { font.family: win.ff; id: tkText
                        anchors { left: box.right; leftMargin: Theme.space3; right: del.left; verticalCenter: parent.verticalCenter }
                        text: tk.modelData.text
                        font.strikeout: tk.modelData.done
                        color: tk.modelData.done ? Theme.textSecondary : Theme.textPrimary
                        // al marcarla, la línea se dibuja de izquierda a derecha antes de guardarla
                        Rectangle {
                            id: strike
                            anchors.verticalCenter: parent.verticalCenter
                            width: 0; height: 1.5; radius: 1
                            color: Theme.textSecondary
                        }
                    }
                    property bool marking: false
                    SequentialAnimation {
                        id: markAnim
                        ScriptAction { script: tk.marking = true }
                        ParallelAnimation {
                            NumberAnimation { target: strike; property: "width"; from: 0; to: Math.min(tkText.contentWidth, tkText.width); duration: 220; easing.type: Easing.OutCubic }
                            SequentialAnimation {
                                NumberAnimation { target: box; property: "scale"; to: 1.25; duration: 110; easing.type: Easing.OutQuad }
                                NumberAnimation { target: box; property: "scale"; to: 1; duration: 160; easing.type: Easing.OutBack }
                            }
                        }
                        ScriptAction { script: Desk.toggleTask(tk.index) }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (tk.modelData.done) Desk.toggleTask(tk.index); else if (!markAnim.running) markAnim.start() }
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
                border.width: 1; border.color: ti.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.innerBorder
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
            clock: [{ k: "h12", t: "Formato", c: [[false, "24 h"], [true, "12 h"]], d: Prefs.clock12h }, { k: "seconds", t: "Segundos", c: yn, d: false },
                    { k: "date", t: "Fecha", c: yn, d: true }, { k: "weather", t: "Clima", c: yn, d: !Desk.widgets.some(w => w.id === "weather") }],
            weather: [{ k: "place", t: "Ciudad", c: yn, d: true }, { k: "range", t: "Máx. y mín.", c: yn, d: true }, { k: "days", t: "Próximos días", c: yn, d: false }, { k: "feels", t: "Sensación y sol", c: yn, d: true }],
            perf: [{ k: "cpu", t: "CPU", c: yn, d: true }, { k: "ram", t: "RAM", c: yn, d: true }, { k: "gpu", t: "GPU", c: yn, d: false }, { k: "disco", t: "Disco", c: yn, d: true },
                   { k: "graficas", t: "Gráficas", c: yn, d: true }, { k: "temp", t: "Temperatura", c: yn, d: false }, { k: "uptime", t: "Encendido", c: yn, d: true }],
            music: [{ k: "style", t: "Estilo", c: [["tarjeta", "Tarjeta"], ["portada", "Portada"], ["letras", "Letras"]], d: "tarjeta" }],
            calendar: [{ k: "sunday", t: "Semana desde", c: [[false, "Lunes"], [true, "Domingo"]], d: false }],
            notes: [{ k: "color", t: "Color", c: [["amarillo", "Amarillo"], ["morado", "Morado"], ["cian", "Cian"]], d: "amarillo" },
                    { k: "big", t: "Letra", c: [[false, "Normal"], [true, "Grande"]], d: false }],
            pomodoro: [{ k: "focus", t: "Enfoque", c: [[25, "25 min"], [45, "45 min"], [50, "50 min"]], d: 25, then: v => Focus.setDurations(v, win.o("break", 5)) },
                       { k: "break", t: "Descanso", c: [[5, "5 min"], [10, "10 min"], [15, "15 min"]], d: 5, then: v => Focus.setDurations(win.o("focus", 25), v) }],
            tasks: [{ k: "hideDone", t: "Hechas", c: [[false, "Mostrar"], [true, "Ocultar"]], d: false }]
        }
        return (per[wid] || []).concat([
            { k: "size", t: "Tamaño", c: [["chico", "Chico"], ["normal", "Normal"], ["grande", "Grande"]], d: "normal" },
            { k: "bg", t: "Fondo", c: [["vidrio", "Vidrio"], ["color", "Color"], ["oscuro", "Oscuro"], ["sutil", "Sutil"], ["ninguno", "Ninguno"]], d: "vidrio" }])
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
            borderColor: Theme.menuBorder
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
                                        color: tile.on ? Theme.accentPurple : th.hovered ? Theme.hoverTint : Theme.cardFill
                                        border.width: tile.on ? 0 : 1; border.color: Theme.innerBorder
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
                                    border.width: on ? 0 : 1; border.color: Theme.innerBorder
                                    Txt { id: cl; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: parent.on ? "white" : Theme.textPrimary }
                                    HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: { Desk.setOpt(win.wid, optRow.modelData.k, parent.modelData[0]); if (optRow.modelData.then) optRow.modelData.then(parent.modelData[0]) } }
                                }
                            }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.dividerColor }
                // estilo, letra y fondo con vista previa: en Personalizar › Widgets
                Rectangle {
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: dh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-desktop-appearance-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: "Diseño, letra y fondo…"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: dh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { wmenu.visible = false; Desk.designTarget = win.wid; Overlays.app("personalizar", "widgets") } }
                }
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
