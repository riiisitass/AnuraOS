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
    QtObject { id: selfRef; readonly property var w: win }     // para pasar la ventana a los widgets en archivo propio

    required property string wid
    required property var screenRef
    screen: screenRef
    readonly property var meta: Desk.info(wid)
    readonly property var pos: Desk.widgets.find(w => w.id === wid) ?? { x: 100, y: 120 }
    // opciones propias del widget (clic derecho › opciones)
    function o(k, d) { return Desk.opt(wid, k, d) }
    readonly property real sz: { Desk.opts; return Desk.scaleOf(wid) }
    // la música en estilo «Portada» es una tarjeta alta con la carátula grande
    readonly property bool cover: wid === "music" && o("style", "letras") === "portada"
    // «Letras»: la canción con su letra sincronizada (línea actual y la siguiente)
    readonly property bool lyricsView: wid === "music" && o("style", "letras") === "letras"
    // el tamaño sale de Desk.sizeOf, la misma cuenta con que se buscan huecos libres
    readonly property var dims: Desk.sizeOf(wid)
    readonly property real cw: dims.w
    readonly property real ch: dims.h
    // letra del widget (clic derecho › Letra): la del sistema, clásica con serifas o monoespaciada
    readonly property string fontKey: o("font", "sistema")
    readonly property string ff: Desk.fontFamily(fontKey)
    // en una pila solo se ve uno; los demás esperan transparentes en el mismo lugar
    readonly property bool onTop: Desk.onTop(wid)
    readonly property var pile: Desk.mates(wid)
    readonly property bool cardHovered: cardHover.hovered
    // Ribbit en «Cápsula» es una píldora de una pieza; sus dos estilos llegan hasta el borde
    readonly property bool capsule: wid === "ribbit" && o("style", "capsula") === "capsula"
    readonly property real pad: wid === "ribbit" ? 0 : Theme.space6
    readonly property bool noBg: Desk.bgOf(wid) === "ninguno"
    // el personaje del fondo pasa por delante (services/Depth.qml): el reloj sin tarjeta, o el que se elija
    readonly property bool deep: Prefs.clockDepth && o("depth", wid === "clock" && noBg)

    // el reloj «Grande» va suelto sobre el fondo: Hyprland desenfocaba lo que quedaba bajo la sombra de la hora
    // como si fuera vidrio. Usa el nombre de los íconos del escritorio, que no lleva desenfoque; el nombre
    // solo se lee al crear la ventana, así que al cambiar de diseño se vuelve a mostrar
    readonly property bool loose: Desk.bigClock(wid)
    property bool renaming: false
    onLooseChanged: { renaming = true; renamed.restart() }
    Timer { id: renamed; interval: 80; onTriggered: win.renaming = false }
    visible: !renaming
    WlrLayershell.namespace: loose ? "anura-desktop" : "anura-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: wid === "tasks" || wid === "notes" || wid === "ribbit" ? layerKeys.mode : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    // Mientras se arrastra, la capa del widget no se mueve ni cambia de tamaño (al agrandarla, el
    // compositor estiraba el último cuadro y la tarjeta se veía enorme y deforme). Lo que sigue al
    // puntero es una foto nítida de la tarjeta en su propia capa; al soltar, el widget aparece ahí.
    property bool dragging: false
    property real rf: 1                  // cuánto se agranda mientras se tira de una esquina
    property bool resizing: false
    // fijado: no se mueve ni cambia de tamaño hasta soltarlo desde su menú
    readonly property bool locked: o("locked", false)
    property real dx: 0
    property real dy: 0
    readonly property real minY: Theme.barMargin + Theme.barHeight + Theme.space2
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    // con un respiro al borde: guardados a 100 % y vistos a 125 % o 150 % quedaban pegados al
    // costado y cortados abajo
    readonly property real edge: Theme.space4
    // dónde descansa: en una pantalla más chica que la de antes sube hasta quedar sobre el dock, no detrás de él (el mismo
    // margen que Desk.freeSpot). Sin tarjeta se queda donde se soltó
    readonly property real maxY: sh - card.height - edge
    readonly property real restX: Math.max(edge, Math.min(sw - card.width - edge, pos.x))
    readonly property real restY: Math.max(minY, Math.min(Prefs.dockAutoHide || noBg ? maxY : sh - card.height - 100, pos.y))
    readonly property real px: Math.max(edge, Math.min(sw - card.width - edge, restX + dx))
    readonly property real py: Math.max(minY, Math.min(maxY, restY + dy))
    anchors { top: true; left: true }
    // quieto durante el arrastre: el puntero se mide contra una ventana que no se mueve
    property real holdX: 0
    property real holdY: 0
    margins.left: dragging ? holdX : px
    margins.top: dragging ? holdY : py
    property string shot: ""
    property var _grab: null             // mantiene viva la foto mientras se usa
    readonly property bool ghostOn: dragging && ghost.item !== null && ghost.item.ready
    LazyLoader {
        id: ghost
        active: win.dragging || dropHold.running
        PanelWindow {
            screen: win.screenRef
            WlrLayershell.namespace: "anura-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            mask: Region {}
            readonly property bool ready: pic.status === Image.Ready
            Image {
                id: pic
                x: win.px; y: win.py
                width: win.cw * win.rf; height: win.ch * win.rf
                source: win.shot
                cache: false; smooth: true
                scale: win.dragging && lifted && !win.resizing ? 1.03 : 1
                property bool lifted: false
                Component.onCompleted: lifted = true
                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
            }
        }
    }
    // al soltar, la foto se queda un instante mientras el compositor ubica la capa: sin parpadeo
    Timer { id: dropHold; interval: 220; onTriggered: { win.shot = ""; win._grab = null } }
    function startDrag() {
        dropHold.stop(); shot = ""; _grab = null      // la espera del arrastre anterior borraba la foto de este
        holdX = px; holdY = py
        dragging = true
        card.grabToImage(r => { win._grab = r; win.shot = r.url }, Qt.size(Math.ceil(card.width * devicePixelRatio), Math.ceil(card.height * devicePixelRatio)))
    }
    // arrastre: lo llaman el fondo de la tarjeta y las piezas que la cubren entera (la cara de Ribbit)
    function dragTo(x, y) {
        if (locked) return
        if (!dragging) startDrag()
        dx = x; dy = y
        Desk.drag = { id: wid, x: px, y: py, w: card.width, h: card.height, ox: 0, oy: 0 }
        Desk.stackHot = noBg ? "" : Desk.stackTarget(wid, px, py, card.width, card.height)
    }
    function drop() {
        if (win.dragging && Desk.stackHot !== "") {
            // soltado encima de otro: comparten el hueco
            Desk.join(win.wid, Desk.stackHot)
            dropHold.restart()
        } else if (win.dragging) {
            let p = Prefs.snapGrid ? Desk.snap(win.px, win.py) : Desk.alignTo(win.wid, win.px, win.py)
            if (win.noBg) p = Qt.point(Math.round(win.px), Math.round(win.py))
            else p = Desk.freeSpot(win.wid, p.x, p.y, card.width, card.height, win.sw, win.sh)
            Desk.move(win.wid, p.x, p.y)
            dropHold.restart()
        }
        win.dx = 0; win.dy = 0
        win.dragging = false
        Desk.drag = null; Desk.stackHot = ""
    }
    color: "transparent"
    implicitWidth: cw
    implicitHeight: ch
    // oculto (también al ocultarse solo) no atrapa clics: quedaba un cuadro invisible sobre el escritorio
    // la zona de clics sale de una pieza que no se escala: la tarjeta entra creciendo desde 0,9 y la región se
    // quedaba con ese tamaño, así que los 14 px del borde (esquinas incluidas) le llegaban al escritorio de atrás
    mask: Region { item: Desk.clean || Desk.zen || !win.onTop || card.hiddenByWindows ? null : hit }
    Item { id: hit; width: win.cw; height: win.ch }

    GlassPanel {
        id: card
        width: win.cw
        height: win.ch
        implicitWidth: 0; implicitHeight: 0
        radius: win.capsule ? height / 2 : Theme.radiusLg
        // fondo: vidrio (normal), más oscuro para leer mejor, o casi invisible
        // «vidrio» = cristal ahumado: tinte gris neutro y bajo (el blur de Hyprland hace el resto),
        // no el azul marino casi negro de los paneles
        tint: Desk.cardTint(win.wid)
        highlight: !win.noBg
        veil: Desk.bgOf(win.wid) === "vidrio" || Desk.bgOf(win.wid) === "color"
        // el canto de luz se enciende al pasar el puntero
        // sin fondo, el borde solo aparece al pasar el puntero o arrastrar, para saber qué se mueve
        borderColor: Desk.stackHot === win.wid ? Theme.accentPurple : cardHover.hovered || win.dragging ? Qt.rgba(1, 1, 1, Theme.isDark ? 0.42 : 0.85) : win.noBg ? "transparent" : Theme.smokeBorder
        HoverHandler { id: cardHover }
        // recién puesto en el escritorio entra creciendo, no de golpe
        property bool born: false
        Component.onCompleted: born = true
        scale: !born ? 0.9 : Desk.clean || Desk.zen || !win.onTop ? 0.96 : 1
        // Auto-ocultar: se desvanecen mientras el escritorio actual tiene ventanas
        readonly property bool hiddenByWindows: Prefs.autoHideWidgets && !win.dragging && (Hyprland.focusedWorkspace?.toplevels?.values?.length ?? 0) > 0
        opacity: !born || Fusion.chrome < 0.5 || hiddenByWindows || !win.onTop || Desk.clean || Desk.zen || win.ghostOn ? 0 : 1
        // arrastrando sigue «visible» aunque transparente: si no, se perdería el puntero a mitad de camino
        visible: opacity > 0 || win.dragging
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // los colores de la carátula, difusos, detrás de la música
        ArtHalo {
            anchors.fill: parent; radius: card.radius
            on: (win.cover || win.lyricsView) && win.o("halo", true) && !win.noBg
            opacity: win.cover ? 0.5 : 0.34
        }
        // arrastre desde el fondo de la tarjeta (umbral de 10 px: un clic no lo mueve)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.dragging ? Qt.ClosedHandCursor : (containsMouse && !win.locked ? Qt.OpenHandCursor : Qt.ArrowCursor)
            hoverEnabled: true
            // posición en pantalla = local + posición de la tarjeta + margen de la capa
            function g(m) { return Qt.point(m.x + win.margins.left, m.y + win.margins.top) }
            property point start
            // recién soltado, la capa todavía viaja a su lugar: el puntero se mediría contra el sitio viejo y un
            // segundo clic parecía un arrastre (el marco se iba solo y el widget quedaba atrás)
            onPressed: m => {
                if (dropHold.running) { m.accepted = false; return }
                if (m.button === Qt.LeftButton) start = g(m)
            }
            onPositionChanged: m => {
                if (!(m.buttons & Qt.LeftButton)) return
                const p = g(m)
                if (!win.dragging && Math.hypot(p.x - start.x, p.y - start.y) < 10) return
                win.dragTo(p.x - start.x, p.y - start.y)
            }
            // si algo le quita el puntero a mitad de camino, el widget queda donde iba: antes volvía a su sitio
            onReleased: win.drop()
            onCanceled: win.drop()
            onClicked: m => { if (m.button === Qt.RightButton) wmenu.openAt(m.x, m.y) }
        }

        // pila: la rueda pasa al siguiente, y los puntos del costado muestran cuál se ve
        WheelHandler {
            enabled: win.pile.length > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property double last: 0
            onWheel: e => { if (Date.now() - last < 280 || e.angleDelta.y === 0) return; last = Date.now(); Desk.rotate(win.wid, e.angleDelta.y < 0 ? 1 : -1) }
        }
        Column {
            visible: win.pile.length > 1
            z: 2
            anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
            spacing: 5
            Repeater {
                model: win.pile
                Rectangle {
                    required property string modelData
                    width: 6; height: modelData === win.wid ? 14 : 6; radius: 3
                    color: Theme.textPrimary; opacity: modelData === win.wid ? 0.95 : 0.4
                    TapHandler { margin: 5; onTapped: Desk.showTop(parent.modelData) }
                    HoverHandler { margin: 5; cursorShape: Qt.PointingHandCursor }
                }
            }
        }

        Loader {
            // el contenido se agranda o achica con el tamaño elegido; con contentScale los textos (Txt) se
            // dibujan como curvas: las letras nativas son mapas de bits y al agrandarlas se pixelaban
            readonly property real contentScale: win.sz
            x: win.pad * win.sz; y: win.pad * win.sz
            width: win.cw / win.sz - win.pad * 2
            height: win.ch / win.sz - win.pad * 2
            scale: win.sz
            transformOrigin: Item.TopLeft
            // se arma sin frenar el arranque del escritorio: cada widget aparece cuando está listo
            asynchronous: true
            sourceComponent: ({ clock: clockW, weather: weatherW, music: musicW, perf: perfW, calendar: calW,
                                notes: notesW, pomodoro: pomoW, tasks: tasksW,
                                battery: batteryW, games: gamesW, photo: photoW, ribbit: ribbitW })[win.wid] ?? null
        }

        // efecto profundidad: el personaje del fondo pasa por delante. Solo se carga el pedazo que queda bajo el
        // widget, así calza con el fondo donde sea que esté
        Loader {
            active: win.deep
            sourceComponent: DepthCut {
                live: win.onTop && !win.dragging && card.visible
                free: true
                width: win.cw; height: win.ch
                sw: win.sw; sh: win.sh
                view: Qt.rect(win.margins.left, win.margins.top, win.cw, win.ch)
                clock: Qt.rect(win.px, win.py, win.cw, win.ch)
            }
        }

        // esquinas y bordes: tirar de cualquiera cambia el tamaño (el lado opuesto no se mueve). El widget
        // crece parejo: en un borde solo cuenta cuánto avanzó ese lado
        Repeater {
            model: [[0, 0, 1, 1], [1, 0, 1, 1], [0, 1, 1, 1], [1, 1, 1, 1],        // esquinas
                    [1, 1, 1, 0], [0, 1, 1, 0], [1, 1, 0, 1], [1, 0, 0, 1]]        // derecha, izquierda, abajo, arriba
            MouseArea {
                id: grip
                required property var modelData
                required property int index
                readonly property int sx: modelData[0]
                readonly property int sy: modelData[1]
                readonly property int ux: modelData[2]
                readonly property int uy: modelData[3]
                readonly property bool corner: index < 4
                readonly property int band: 7                    // grosor de un borde que se puede tomar
                z: 5
                enabled: !win.locked
                width: corner ? 22 : ux ? band : card.width - 44
                height: corner ? 22 : uy ? band : card.height - 44
                x: corner ? sx * (card.width - width) : ux ? sx * (card.width - band) : 22
                y: corner ? sy * (card.height - height) : uy ? (index === 6 ? card.height - band : 0) : 22
                hoverEnabled: true; preventStealing: true
                cursorShape: !corner ? (ux ? Qt.SizeHorCursor : Qt.SizeVerCursor) : sx === sy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                property point start
                function g(m) { return Qt.point(x + m.x + win.margins.left, y + m.y + win.margins.top) }
                onPressed: m => { if (dropHold.running) { m.accepted = false; return } start = g(m) }
                onPositionChanged: m => {
                    if (!pressed) return
                    const p = g(m), ddx = (p.x - start.x) * (sx ? 1 : -1), ddy = (p.y - start.y) * (sy ? 1 : -1)
                    if (!win.resizing) { if (Math.hypot(ddx, ddy) < 4) return; win.resizing = true; win.startDrag() }
                    // el lado que más avanzó manda; ni más grande que la pantalla ni fuera de los límites
                    let f = Math.max(ux ? (win.cw + ddx) / win.cw : 0, uy ? (win.ch + ddy) / win.ch : 0)
                    f = Math.min(f, (sx ? win.sw - win.edge - win.holdX : win.holdX + win.cw - win.edge) / win.cw,
                                    (sy ? win.sh - win.edge - win.holdY : win.holdY + win.ch - win.minY) / win.ch)
                    f = Math.max(Desk.minScale / win.sz, Math.min(Desk.maxScale / win.sz, f))
                    win.rf = f
                    win.dx = sx ? 0 : win.cw * (1 - f); win.dy = sy ? 0 : win.ch * (1 - f)
                }
                function drop() {
                    if (!win.resizing) return
                    const f = win.rf, nx = win.holdX + win.dx, ny = win.holdY + win.dy
                    win.rf = 1; win.dx = 0; win.dy = 0
                    Desk.resize(win.wid, win.sz * f, nx, ny)
                    dropHold.restart()
                    win.dragging = false; win.resizing = false
                }
                onReleased: drop()
                onCanceled: drop()
                // esquina: un punto; borde: una rayita que aparece al pasar por encima
                Rectangle {
                    anchors.centerIn: parent
                    width: grip.corner ? 10 : grip.ux ? 4 : 28; height: grip.corner ? 10 : grip.uy ? 4 : 28
                    radius: Math.min(width, height) / 2
                    color: grip.corner ? "white" : Theme.accentPurple; border.width: grip.corner ? 2 : 0; border.color: Theme.accentPurple
                    opacity: grip.containsMouse || grip.pressed ? 1 : grip.corner && cardHover.hovered ? 0.55 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                }
            }
        }
    }

    // ── Reloj ── (la esfera está en components/ClockFace.qml)
    Component {
        id: clockW
        ClockFace {
            st: win.o("style", "normal")
            plain: win.dragging
            fontFamily: win.ff
            h12: win.o("h12", Prefs.clock12h)
            secs: win.o("seconds", false)
            showDate: win.o("date", true)
            showBar: win.o("bar", true)
            tone: win.o("tone", ""); edge: win.o("edge", ""); glass: win.o("mat", "solido") === "cristal"
            res: win.sz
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
                    Txt { font.family: win.ff; width: implicitWidth; visible: win.o("feels", true) && Weather.feels !== ""; text: "Sensación " + Weather.feels + (Weather.sunrise ? " · sol " + Clock.text24(Weather.sunrise) + "–" + Clock.text24(Weather.sunset) : ""); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; style: win.noBg ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.45) }
                }
            }
            // próximas horas (opción del widget)
            Row {
                id: hoursRow
                visible: win.o("hours", false)
                readonly property bool both: visible && win.o("days", false)
                readonly property real lift: visible ? height + (both ? 24 : 12) : 0   // lo que sube el resto
                anchors { bottom: parent.bottom; bottomMargin: both ? 6 : 0 }
                width: parent.width; height: visible ? 56 : 0
                Repeater {
                    model: hoursRow.visible ? Weather.hours : []
                    Column {
                        required property var modelData
                        required property int index
                        width: hoursRow.width / Math.max(1, Weather.hours.length); spacing: 3
                        Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.t; color: index === 0 ? Theme.textPrimary : Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: index === 0 ? Font.DemiBold : Font.Normal }
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: modelData.icon; size: 18; color: Weather.tintFor(modelData.icon); tinted: color !== Theme.textPrimary }
                        Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.temp; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                    }
                }
            }
            // pronóstico de hoy, mañana y pasado (opción del widget)
            Row {
                anchors { bottom: parent.bottom; bottomMargin: hoursRow.lift }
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
                            Rectangle { anchors.fill: parent; radius: 2; color: Theme.surfaceHigh }
                            Rectangle {
                                x: parent.width * (+modelData.min - parent.lo) / parent.span
                                width: Math.max(height, parent.width * (+modelData.max - +modelData.min) / parent.span)
                                height: parent.height; radius: 2
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentPurple } GradientStop { position: 1; color: Theme.warning } }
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
                anchors { bottom: parent.bottom; bottomMargin: hoursRow.lift }
                width: parent.width
                visible: !(win.o("days", false) && Weather.days.length > 0)
                Txt { font.family: win.ff; width: parent.width; text: Weather.desc || "Sin datos del clima"; font.weight: Font.Medium }
                Txt { font.family: win.ff; width: parent.width; visible: win.o("range", true); text: Weather.range; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            }
        }
    }
    // ── Música ── (MusicWidget.qml)
    Component { id: musicW; MusicWidget { win: selfRef.w } }
    // ── Baterías, juegos, foto y Ribbit ──
    Component { id: batteryW; BatteryWidget { win: selfRef.w } }
    Component { id: gamesW; GamesWidget { win: selfRef.w } }
    Component { id: photoW; PhotoWidget { win: selfRef.w } }
    Component { id: ribbitW; RibbitWidget { win: selfRef.w } }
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
                        width: parent.width; height: 8; radius: 4; color: Theme.surfaceHigh
                        Rectangle {
                            width: Math.max(8, parent.width * modelData.v()); height: 8; radius: 4
                            Behavior on width { NumberAnimation { duration: Motion.ambient } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                // sobre 85 % la barra pasa a naranja: se nota cuando algo está al límite
                                GradientStop { position: 0.0; color: modelData.v() > 0.85 ? Theme.warning : Theme.accentPurple }
                                GradientStop { position: 1.0; color: modelData.v() > 0.85 ? Theme.error : Theme.accentPurple }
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
                            // línea de base: recién encendido la gráfica parte por la derecha y quedaba como una rayita suelta
                            c.fillStyle = Theme.hoverTint; c.fillRect(0, height - 1, width, 1)
                            const p = pts; if (p.length < 2) return
                            const n = 39, off = n - (p.length - 1), xy = i => [(i + off) / n * width,      // lo de ahora, siempre a la derecha
                                                                                  height - 1 - p[i] * (height - 2)]
                            c.beginPath(); c.moveTo(off / n * width, height)
                            p.forEach((v, i) => { const q = xy(i); c.lineTo(q[0], q[1]) })
                            c.lineTo(width, height); c.closePath()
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
                for (let i = 0; i < Math.ceil((first + days) / 7) * 7; i++) { const d = i - first + 1; out.push(d >= 1 && d <= days ? d : 0) }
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
                // cuatro, cinco o seis semanas: siempre reparten todo el alto, sin una franja vacía abajo
                readonly property real rh: (win.ch / win.sz - win.pad * 2 - 28 - cal.spacing - 24) / (cal.cells.length / 7)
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
                        opacity: past ? 0.55 : 1
                        width: g.cw; height: g.rh
                        Rectangle {
                            anchors.centerIn: parent; width: 28; height: 28; radius: 14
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
                width: parent.width; spacing: Theme.space2
                readonly property int words: Desk.notes.trim() === "" ? 0 : Desk.notes.trim().split(/\s+/).length
                Txt { font.family: win.ff; width: parent.width - wc.width - 10 - Theme.space2 * 2; text: "Nota"; font.weight: Font.DemiBold }
                Txt { id: wc; font.family: win.ff; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.labelSize
                      text: parent.words === 0 ? "" : parent.words === 1 ? "1 palabra" : parent.words + " palabras" }
                Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter
                            color: ({ morado: Theme.accentPurple, cian: Theme.accentCyan })[win.o("color", "amarillo")] ?? Theme.warning }
            }
            // la nota larga se desplaza con la rueda y sigue al cursor: antes el texto se salía de la tarjeta
            Flickable {
                id: noteFlick
                width: parent.width
                height: win.ch / win.sz - Theme.space6 * 2 - 28
                contentWidth: width; contentHeight: note.height
                clip: true; boundsBehavior: Flickable.StopAtBounds
                function follow(r) {
                    if (r.y < contentY) contentY = r.y
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
                }
                TextEdit {
                    id: note
                    width: noteFlick.width - Theme.space2
                    height: Math.max(implicitHeight, noteFlick.height)
                    text: Desk.notes
                    wrapMode: TextEdit.Wrap
                    color: Theme.textPrimary
                    selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                    font.family: win.ff
                    font.pixelSize: win.o("big", false) ? Theme.bodySize + 4 : Theme.bodySize
                    onTextChanged: if (text !== Desk.notes) Desk.setNotes(text)
                    onCursorRectangleChanged: if (activeFocus) noteFlick.follow(cursorRectangle)
                    TextGrip { field: note; host: win }
                    // texto guía arriba, donde empieza a escribirse, con un lápiz
                    Row {
                        visible: note.text === "" && !note.activeFocus
                        spacing: Theme.space2
                        opacity: 0.8
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "document-edit-symbolic"; size: 14 }
                        Txt { font.family: win.ff; width: implicitWidth; text: "Escribe una nota…"; color: Theme.textSecondary }
                    }
                }
                Rectangle {   // por dónde va
                    visible: noteFlick.contentHeight > noteFlick.height + 1
                    x: noteFlick.width - width; width: 3; radius: 1.5; color: Theme.separator
                    height: Math.max(20, noteFlick.height * noteFlick.height / noteFlick.contentHeight)
                    y: noteFlick.contentY + (noteFlick.height - height) * noteFlick.contentY / Math.max(1, noteFlick.contentHeight - noteFlick.height)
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
                color: Theme.surfaceHigh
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
                            color: on ? Theme.tonalContainer : "transparent"
                            Txt { font.family: win.ff; id: ml; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium; color: parent.on ? Theme.inkOnTonal : Theme.textSecondary }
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
                    Connections { target: Theme; function onIsDarkChanged() { pr.requestPaint() } }
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset()
                        const c = width / 2, r = c - 6
                        ctx.lineWidth = 8; ctx.lineCap = "round"
                        ctx.strokeStyle = Theme.hoverTint
                        ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
                        const g = ctx.createLinearGradient(0, 0, width, height)
                        // en descanso el aro pasa a verde-cian
                        g.addColorStop(0, brk ? Theme.success : Theme.accentPurple); g.addColorStop(1, Theme.accentPurple)
                        ctx.strokeStyle = g
                        const end = -Math.PI / 2 + Math.PI * 2 * Math.max(0.001, 1 - p)
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, end); ctx.stroke()
                        // un punto blanco marca por dónde va
                        const ex = c + r * Math.cos(end), ey = c + r * Math.sin(end)
                        ctx.fillStyle = "white"
                        ctx.beginPath(); ctx.arc(ex, ey, 3, 0, Math.PI * 2); ctx.fill()
                    }
                }
                Column {
                    anchors.centerIn: parent
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Focus.text; font.family: win.fontKey === "sistema" ? Theme.fontMono : win.ff; font.pixelSize: 34 }
                    Txt { font.family: win.ff; anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Focus.running ? "Termina a " + Clock.theHour(new Date(Date.now() + Focus.left * 1000)) : "Sesión " + Focus.session + " de 4"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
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
                GlassButton { themeIcon: "view-refresh-symbolic"; enabled: Focus.running || Focus.left < Focus.total; opacity: enabled ? 1 : 0.45; Accessible.name: "Reiniciar el temporizador"; onClicked: Focus.reset() }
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
                    Txt { font.family: win.ff; width: parent.width - clr.width; readonly property int pend: Desk.tasks.filter(t => !t.done).length; text: Desk.tasks.length === 0 ? "Lista vacía" : pend === 0 ? "Tareas completadas" : pend === 1 ? "1 pendiente" : pend + " pendientes"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    Txt { font.family: win.ff;
                        id: clr
                        visible: Desk.tasks.some(t => t.done)
                        width: visible ? 96 : 0
                        horizontalAlignment: Text.AlignRight
                        text: "Borrar completadas"; color: Theme.accentPurple; font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                        TapHandler { cursorShape: Qt.PointingHandCursor; onTapped: Desk.clearDone() }
                    }
                }
                // barra de avance: cuánto de la lista ya está hecho
                Item { width: 1; height: Theme.space2; visible: Desk.tasks.length > 0 }
                Rectangle {
                    visible: Desk.tasks.length > 0
                    width: parent.width; height: 4; radius: 2
                    color: Theme.surfaceHigh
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
                id: taskList
                clip: true
                spacing: Theme.space2
                model: Desk.tasks
                // marcar o borrar rehace la lista: se queda donde estaba en vez de saltar arriba
                function keep(change) { const y = contentY; change(); forceLayout(); contentY = Math.max(0, Math.min(y, contentHeight - height)) }
                Connections { target: Desk; function onRestoring(change) { taskList.keep(change) } }
                // estado vacío: ícono y mensaje centrados en vez de un hueco
                Column {
                    visible: Desk.tasks.length === 0
                    anchors.centerIn: parent
                    width: parent.width
                    spacing: Theme.space2
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "checkbox-checked-symbolic"; size: 32; opacity: 0.5 }
                    Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Sin tareas pendientes"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Txt { font.family: win.ff; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Agrega una tarea abajo"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                }
                delegate: Rectangle {
                    id: tk
                    // aparte de «visible», que es falso mientras el widget aún no se muestra: la lista nacía desplazada
                    readonly property bool listed: !(win.o("hideDone", false) && modelData.done)
                    visible: listed
                    height: listed ? Math.max(40, tkText.implicitHeight + Theme.space3 * 2) : -ListView.view.spacing
                    HoverHandler { id: tkHover }
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    radius: Theme.radiusXs + 2
                    color: Theme.surfaceHigh
                    border.width: 1; border.color: Theme.innerBorder
                    Rectangle {
                        id: box
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18; radius: 5
                        color: "transparent"
                        gradient: tk.modelData.done || tk.marking ? doneGrad : null
                        Gradient { id: doneGrad; orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Theme.accentPurple }
                            GradientStop { position: 1; color: Theme.accentPurple } }
                        border.width: tk.modelData.done || tk.marking ? 0 : 1.5
                        border.color: Theme.textSecondary
                        Icon { anchors.centerIn: parent; visible: tk.modelData.done; themeName: "object-select-symbolic"; size: 12; color: "white" }
                    }
                    Txt { font.family: win.ff; id: tkText
                        anchors { left: box.right; leftMargin: Theme.space3; right: del.left; verticalCenter: parent.verticalCenter }
                        text: tk.modelData.text
                        wrapMode: Text.Wrap; maximumLineCount: 2
                        font.strikeout: tk.modelData.done
                        color: tk.modelData.done ? Theme.textSecondary : Theme.textPrimary
                        // al marcarla, la línea se dibuja de izquierda a derecha antes de guardarla
                        Rectangle {
                            id: strike
                            visible: tkText.lineCount === 1      // en dos líneas cruzaría por el medio de ambas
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
                            NumberAnimation { target: strike; property: "width"; from: 0; to: Math.min(tkText.contentWidth, tkText.width); duration: Motion.release; easing.type: Easing.OutCubic }
                            SequentialAnimation {
                                NumberAnimation { target: box; property: "scale"; to: 1.25; duration: Motion.press; easing.type: Easing.OutQuad }
                                NumberAnimation { target: box; property: "scale"; to: 1; duration: Motion.fast; easing.type: Easing.OutBack }
                            }
                        }
                        ScriptAction { script: { const i = tk.index; taskList.keep(() => Desk.toggleTask(i)) } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (tk.modelData.done) { const i = tk.index; taskList.keep(() => Desk.toggleTask(i)) } else if (!markAnim.running) markAnim.start() }
                    IslandButton { id: del; width: 28; height: 28; padding: 7; anchors { right: parent.right; rightMargin: Theme.space1; verticalCenter: parent.verticalCenter }
                        opacity: tkHover.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        onClicked: { const i = tk.index; taskList.keep(() => Desk.removeTask(i)) } Icon { name: "close"; size: 12; color: Theme.textSecondary } }
                }
            }
            Rectangle {
                id: input
                anchors.bottom: parent.bottom
                width: parent.width; height: 40
                radius: Theme.radiusXs + 2
                color: Theme.surfaceHigh
                border.width: 1; border.color: ti.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.innerBorder
                Txt { font.family: win.ff; id: plus; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "+"; color: Theme.accentPurple; font.pixelSize: Theme.bodySize + 4 }
                TextInput {
                    id: ti
                    anchors { left: plus.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    color: Theme.textPrimary
                    font.family: win.ff; font.pixelSize: Theme.bodySize
                    clip: true
                    onAccepted: { Desk.addTask(text); text = ""; taskList.forceLayout(); taskList.positionViewAtEnd() }
                    Txt { font.family: win.ff; anchors.fill: parent; visible: ti.text === ""; text: "Agregar una tarea"; color: Theme.textSecondary }
                    TextGrip { field: ti; host: win }
                }
            }
        }
    }

    // clic derecho: opciones del widget y «Quitar del escritorio»
    readonly property var spec: {
        const yn = [[true, "Sí"], [false, "No"]]
        const per = {
            clock: [{ k: "h12", t: "Formato", c: [[false, "24 h"], [true, "12 h"]], d: Prefs.clock12h }, { k: "seconds", t: "Segundos", c: yn, d: false },
                    { k: "date", t: "Fecha", c: yn, d: true }, { k: "weather", t: "Clima", c: yn, d: !Desk.widgets.some(w => w.id === "weather") },
                    { k: "bar", t: "Barra del día", c: yn, d: true },
                    { k: "mat", t: "Números", c: [["solido", "Sólidos"], ["cristal", "Cristal"]], d: "solido" },
                    { k: "tone", t: "Color", c: Desk.tones, d: "" }, { k: "edge", t: "Borde", c: Desk.edges, d: "" }],
            weather: [{ k: "place", t: "Ciudad", c: yn, d: true }, { k: "range", t: "Máx. y mín.", c: yn, d: true }, { k: "days", t: "Próximos días", c: yn, d: false }, { k: "hours", t: "Por horas", c: yn, d: false }, { k: "feels", t: "Sensación y sol", c: yn, d: true }],
            perf: [{ k: "cpu", t: "CPU", c: yn, d: true }, { k: "ram", t: "RAM", c: yn, d: true }, { k: "gpu", t: "GPU", c: yn, d: false }, { k: "disco", t: "Disco", c: yn, d: true },
                   { k: "graficas", t: "Gráficas", c: yn, d: true }, { k: "temp", t: "Temperatura", c: yn, d: false }, { k: "uptime", t: "Encendido", c: yn, d: true }],
            music: [{ k: "style", t: "Estilo", c: [["tarjeta", "Tarjeta"], ["portada", "Portada"], ["letras", "Letras"]], d: "letras" }, { k: "halo", t: "Color del álbum", c: yn, d: true }],
            ribbit: [{ k: "style", t: "Estilo", c: [["capsula", "Cápsula"], ["tarjeta", "Tarjeta"]], d: "capsula" }],
            photo: [{ k: "every", t: "Cambiar", c: [[1, "Cada hora"], [24, "Cada día"], [0, "Nunca"]], d: 1 }],
            games: [{ k: "names", t: "Nombres", c: yn, d: true }],
            calendar: [{ k: "sunday", t: "Semana desde", c: [[false, "Lunes"], [true, "Domingo"]], d: false }],
            notes: [{ k: "color", t: "Color", c: [["amarillo", "Amarillo"], ["morado", "Zafiro"], ["cian", "Cian"]], d: "amarillo" },
                    { k: "big", t: "Letra", c: [[false, "Normal"], [true, "Grande"]], d: false }],
            pomodoro: [{ k: "focus", t: "Enfoque", c: [[25, "25 min"], [45, "45 min"], [50, "50 min"]], d: 25, then: v => Focus.setDurations(v, win.o("break", 5)) },
                       { k: "break", t: "Descanso", c: [[5, "5 min"], [10, "10 min"], [15, "15 min"]], d: 5, then: v => Focus.setDurations(win.o("focus", 25), v) }],
            tasks: [{ k: "hideDone", t: "Hechas", c: [[false, "Mostrar"], [true, "Ocultar"]], d: false }]
        }
        const wide = [["normal", "Normal"], ["ancho", "Ancho"]], tall = wide.concat([["alto", "Alto"]])
        const shape = ({ weather: wide, perf: wide, calendar: wide, battery: wide, ribbit: wide, notes: tall, tasks: tall, photo: tall })[wid]
        return (per[wid] || []).concat(shape ? [{ k: "shape", t: "Forma", c: shape, d: "normal" }] : []).concat([
            { k: "bg", t: "Fondo", c: [["vidrio", "Vidrio"], ["color", "Color"], ["oscuro", "Oscuro"], ["sutil", "Sutil"], ["ninguno", "Ninguno"]], d: "vidrio" }],
            Prefs.clockDepth ? [{ k: "depth", t: "Profundidad", c: [[true, "Detrás del personaje"], [false, "No"]], d: wid === "clock" && noBg }] : [])
    }
    PopupWindow {
        id: wmenu
        property point at: Qt.point(0, 0)
        // al costado del widget, para ver cómo queda mientras se cambia; si no cabe a ningún lado, en el puntero
        function openAt(mx, my) {
            const gap = Theme.space2
            if (win.px + win.cw + gap + implicitWidth <= win.sw - gap) at = Qt.point(win.cw + gap, 0)
            else if (win.px - gap - implicitWidth >= gap) at = Qt.point(-gap - implicitWidth, 0)
            else at = Qt.point(mx, my)
            visible = true
        }
        onVisibleChanged: if (visible) Desk.menuOn = win.wid; else Desk.menuDone(win.wid)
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
            focus: true
            Keys.onEscapePressed: wmenu.visible = false
            borderColor: Theme.menuBorder
            radius: Theme.radiusLg
            Column {
                id: mcol
                x: Theme.space3; y: Theme.space3; width: parent.width - Theme.space3 * 2
                spacing: Theme.space2
                Row {
                    width: parent.width; height: 28; spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: win.meta?.icon ?? "preferences-other-symbolic"; size: 16 }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24; text: win.meta?.name ?? "Widget"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 1; elide: Text.ElideRight }
                }
                Repeater {
                    model: win.spec
                    Item {
                        id: optRow
                        required property var modelData
                        readonly property var cur: win.o(modelData.k, modelData.d)
                        readonly property bool tiles: !!modelData.tiles
                        // sí o no: un interruptor, y se puede tocar toda la fila
                        readonly property bool yesNo: modelData.c.length === 2 && modelData.c[0][1] === "Sí"
                        function pick(v) { if (modelData.k === "bg") Desk.setOpt(win.wid, "alpha", -1); Desk.setOpt(win.wid, modelData.k, v); if (modelData.then) modelData.then(v) }
                        width: mcol.width; height: tiles ? 22 + tileFlow.implicitHeight + Theme.space2 : Math.max(36, chips.implicitHeight + Theme.space2)
                        Rectangle {
                            visible: optRow.yesNo
                            x: -Theme.space1; width: parent.width + Theme.space1 * 2; height: 36; radius: Theme.radiusMd
                            color: ynh.hovered ? Theme.hoverTint : "transparent"
                            HoverHandler { id: ynh; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: optRow.pick(!optRow.cur) }
                        }
                        Switch { visible: optRow.yesNo; anchors { right: parent.right; verticalCenter: parent.verticalCenter } checked: !!optRow.cur; label: optRow.modelData.t; onToggled: v => optRow.pick(v) }
                        Txt { width: optRow.yesNo ? parent.width - 60 : 96; y: 18 - height / 2; text: optRow.modelData.t; color: Theme.textSecondary; elide: Text.ElideRight }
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
                                        color: tile.on ? Theme.tonalContainer : th.hovered ? Theme.hoverTint : Theme.cardFill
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
                                            color: tile.on ? Theme.inkOnTonal : Theme.textPrimary
                                        }
                                        Icon { visible: !!tile.modelData[4]; anchors.centerIn: parent; size: 24; themeName: tile.modelData[4] || ""; color: tile.on ? Theme.inkOnTonal : Theme.textPrimary }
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
                            visible: !optRow.tiles && !optRow.yesNo
                            x: 100; y: 4; width: parent.width - 100; spacing: Theme.space1
                            Repeater {
                                model: optRow.tiles || optRow.yesNo ? [] : optRow.modelData.c
                                Rectangle {
                                    required property var modelData
                                    readonly property bool on: optRow.cur === modelData[0]
                                    // colores: un círculo en vez del nombre
                                    readonly property bool dot: modelData.length > 2
                                    width: dot ? 28 : Math.max(52, cl.implicitWidth + Theme.space3 * 2); height: 28; radius: 14
                                    color: dot ? modelData[2] : on ? Theme.tonalContainer : ch.hovered ? Theme.hoverTint : "transparent"
                                    border.width: dot ? (on ? 3 : 1) : on ? 0 : 1; border.color: dot && on ? Theme.accentPurple : Theme.innerBorder
                                    Txt { id: cl; visible: !parent.dot; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; font.pixelSize: Theme.labelSize + 1; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary }
                                    HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: optRow.pick(parent.modelData[0]) }
                                }
                            }
                        }
                    }
                }
                // opacidad del vidrio, fina
                Item {
                    visible: !win.noBg && win.wid !== "photo"
                    width: parent.width; height: 32
                    Txt { width: 96; anchors.verticalCenter: parent.verticalCenter; text: "Opacidad"; color: Theme.textSecondary }
                    QSlider {
                        x: 100; width: parent.width - 100 - Theme.space2; anchors.verticalCenter: parent.verticalCenter
                        value: win.o("alpha", card.tint.a)
                        onMoved: v => Desk.setOpt(win.wid, "alpha", Math.round(v * 50) / 50)
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Theme.dividerColor }
                Rectangle {
                    visible: win.pile.length > 1
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: lh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "view-restore-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: "Sacar de la pila"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: lh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.leave(win.wid) } }
                }
                Rectangle {
                    visible: win.wid === "weather"
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: cyh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "mark-location-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: "Cambiar ciudad…"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: cyh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Overlays.app("personalizar", "widgets") } }
                }
                // estilo, letra y fondo con vista previa: en Personalizar › Widgets
                Rectangle {
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: dh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "preferences-desktop-appearance-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: "Diseño, fuente y fondo…"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: dh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { wmenu.visible = false; Desk.designTarget = win.wid; Overlays.app("personalizar", "widgets") } }
                }
                Rectangle {
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: lkh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: win.locked ? "changes-allow-symbolic" : "changes-prevent-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: win.locked ? "Dejar de fijar" : "Fijar en su sitio"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: lkh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.setOpt(win.wid, "locked", !win.locked) } }
                }
                Rectangle {
                    visible: Desk.touched(win.wid)
                    width: parent.width; height: 36; radius: Theme.radiusMd
                    color: rsh.hovered ? Theme.hoverTint : "transparent"
                    Row {
                        x: Theme.space2; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "edit-undo-symbolic"; size: 16 }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: 240; text: "Restablecer"; elide: Text.ElideRight }
                    }
                    HoverHandler { id: rsh }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.resetOpts(win.wid) } }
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
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.takeOff(win.wid) } }
                }
            }
        }
    }
    LayerKeys { id: layerKeys; enabled: wid === "tasks" || wid === "notes" || wid === "ribbit" }
}
