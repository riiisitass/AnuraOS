import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Asistente del primer inicio (Figma Frames 1–5): Bienvenida, Apariencia y
// perfil, Colores y fondo, Material y Sonidos. Lo elegido queda en
// ~/.local/state/anura/setup.json; el color, el fondo, el modo y el material se
// aplican al momento, y el estilo, el perfil y el sonido al terminar (apply). Para repetirlo: ipc call setup start 0
//
// Rendimiento (llvmpipe): la única animación continua es el reposo del logo, y solo en la portada. El fondo se
// acerca y las ondas se abren una vez, con la entrada (introT).
OverlayWindow {
    id: win
    name: "setup"
    fullScreen: true
    dismissable: false          // solo se cierra con sus botones (antes un clic en el fondo la quitaba)

    property int step: 0                       // 0 bienvenida · 1..4 pasos
    property int _prevStep: 0
    property int stepDir: 1
    onStepChanged: {
        stepDir = step >= _prevStep ? 1 : -1; _prevStep = step
        if (step === 4) Overlays.setupEnding = true
        if (step === 0) win.playIntro()
        else if (!calm) paneIn.restart()
    }
    property string layout: "anura"
    property string profile: "trabajo"
    property string material: "glass"
    property string sound: "original"
    // la primera vez se aplica todo lo que se ve marcado; al repetir el asistente, solo lo que se toque
    property bool fresh: false
    property var touched: ({})
    function pick(k, v) { win[k] = v; const t = Object.assign({}, touched); t[k] = true; touched = t }
    readonly property var layouts: ({
        anura:   { dockSize: "normal", dockAutoHide: false, tiling: false, autoHideWidgets: false },
        grande:  { dockSize: "grande", dockAutoHide: false, tiling: false, autoHideWidgets: false },
        mosaico: { dockSize: "normal", dockAutoHide: false, tiling: true,  autoHideWidgets: true },
        minimal: { dockSize: "normal", dockAutoHide: true,  tiling: false, autoHideWidgets: true }
    })
    function apply() {
        const l = layouts[layout]
        if (l && (fresh || touched.layout)) for (const k in l) if (Prefs[k] !== l[k]) Prefs.set(k, l[k])
        if (fresh || touched.profile) { const old = Prefs.profile; Prefs.set("profile", profile); Pins.applyProfile(profile, old) }
        if ((fresh || touched.sound) && Prefs.sound !== sound) Prefs.set("sound", sound)
    }
    property bool skipped: false               // quien se salta la bienvenida quiere llegar ya: sin presentación
    property bool leaving: false               // salida suave hacia el escritorio

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura"

    FileView {
        id: saved
        path: win.stateDir + "/setup.json"
        printErrors: false
        onLoaded: {
            try {
                const o = JSON.parse(text())
                win.layout = win.layouts[o.layout] ? o.layout : win.layout
                win.profile = Prefs.profile; win.sound = Prefs.sound
                win.material = ({ liquid: "glass", sutil: "translucido", solido: "solido" })[Prefs.glass] ?? win.material
            } catch (e) { /* dañado: quedan los valores iniciales */ }
        }
        onLoadFailed: { win.fresh = true; first.start(); win.begin() }
    }
    // la primera vez se abre apenas el fondo está cargado (antes esperaba siempre 800 ms); si tarda, no espera más de eso
    Timer { id: first; interval: 800; onTriggered: win.launch() }
    function begin() { if (first.running && bgNow.status === Image.Ready) launch() }
    function launch() { first.stop(); win.step = 0; Overlays.open("setup") }
    onShownChanged: if (shown) { leaving = false; playIntro() }

    function finish(skip) {
        if (leaving) return          // un segundo Enter durante la salida
        skipped = !!skip
        if (!skip) apply()
        // saltado al repetirlo: nada se aplicó, así que tampoco se anota
        if (skip && !fresh) { leaving = true; bye.restart(); return }
        const o = { layout, profile, material, sound, done: true }
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf %s "$2" > "$1/setup.json"', "sh", stateDir, JSON.stringify(o)])
        leaving = true
        bye.restart()
    }
    Timer { id: bye; interval: 380; onTriggered: { if (!skipped && !Overlays.ribbitMet) Overlays.open("ribbit-welcome"); else Overlays.close(); Overlays.setupEnding = false; Ribbit.celebrate(8) } }
    // muestra del tema de sonido (los mismos .wav que suenan con cada aviso)
    function preview(id) { Notifs.chime(id) }

    onKeyPressed: event => {
        if (event.key === Qt.Key_Escape) { if (step > 0) step--; event.accepted = true; return }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (step < 4) step++; else finish(); event.accepted = true }
    }

    // entrada escalonada de la portada: logo → ondas → saludo → nombre → frase → botones (un solo reloj: introT)
    property real introT: 1
    NumberAnimation { id: intro; target: win; property: "introT"; from: 0; to: 1; duration: Motion.setupIntro * 0.75; easing.type: Easing.Linear }
    function playIntro() { intro.restart(); heroLogo.replay() }
    // progreso propio de cada pieza: arranca a los `d` ms y dura 520 ms (OutCubic)
    function stagger(d, len) { const q = Math.max(0, Math.min(1, (introT * Motion.setupIntro - d) / (len || 520))); return 1 - Math.pow(1 - q, 3) }
    readonly property bool calm: Prefs.calm || SystemStatus.gameMode
    // cada paso llega por partes: las tarjetas entran una tras otra (el mismo reloj para todos)
    property real paneT: 1
    NumberAnimation { id: paneIn; target: win; property: "paneT"; from: 0; to: 1; duration: Motion.reveal }
    function part(i) { const q = Math.max(0, Math.min(1, (paneT * Motion.reveal - i * 60) / 420)); return 1 - Math.pow(1 - q, 3) }

    // ── Atmósfera: fondo nítido con fundido al cambiar de fondo o de modo, y velo de vidrio ──
    Item {
        anchors.fill: parent
        // entra un poco más cerca y se asienta; al terminar vuelve a acercarse, como si se cruzara hacia el escritorio
        scale: (win.calm ? 1 : 1.07 - 0.07 * win.stagger(0, 1500)) * (win.leaving && !win.calm ? 1.04 : 1)
        Image {
            id: bgNow
            onStatusChanged: win.begin()
            anchors.fill: parent
            source: Paths.url(Wallpaper.source)
            sourceSize.width: 1920
            fillMode: Image.PreserveAspectCrop
            smooth: true
            cache: false
        }
        // el fondo anterior se queda encima y se desvanece (crossfade)
        Image {
            id: bgOld
            anchors.fill: parent
            sourceSize.width: 1920
            fillMode: Image.PreserveAspectCrop
            smooth: true
            cache: false
            opacity: 0
            visible: opacity > 0
            NumberAnimation on opacity { id: bgFade; running: false; from: 1; to: 0; duration: Motion.enter; easing.type: Easing.InOutQuad }
            onOpacityChanged: if (opacity === 0) source = ""
        }
        Connections {
            target: Wallpaper
            function onSourceChanged() {
                bgOld.source = bgNow.source
                bgOld.opacity = 1
                bgFade.restart()
            }
        }
        // velo equilibrado: deja ver el fondo y asegura contraste (tinta #11151E de día, blanco de noche)
        Rectangle {
            anchors.fill: parent
            color: Theme.isDark ? Qt.rgba(12/255, 15/255, 24/255, 0.44) : Qt.rgba(248/255, 250/255, 253/255, 0.54)
            Behavior on color { ColorAnimation { duration: Motion.settle; easing.type: Easing.InOutQuad } }
        }
    }

    // todo el contenido sale junto al terminar
    Item {
        id: stage
        anchors.fill: parent
        opacity: win.leaving ? 0 : 1
        scale: win.leaving ? 1.03 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }

    component Next: Rectangle {
        id: nx
        property string label: "Siguiente"
        signal clicked()
        property bool arrow: true
        width: Math.max(156, nrow.implicitWidth + Theme.space6 * 2 + 8); height: 48; radius: 24
        // llamado a la acción: acento plano, sin degradado ni borde
        color: nma.containsMouse ? Qt.lighter(Theme.accentSolid, 1.08) : Theme.accentSolid
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        scale: nma.pressed ? 0.95 : nma.containsMouse ? 1.03 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.005 } }
        Row {
            id: nrow
            anchors.centerIn: parent; spacing: Theme.space2
            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: nx.label; color: "white"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
            // la flecha se adelanta al pasar por encima: el botón dice hacia dónde lleva
            Icon {
                visible: nx.arrow; anchors.verticalCenter: parent.verticalCenter; themeName: "go-next-symbolic"; size: 16; color: "white"
                transform: Translate { x: nma.containsMouse ? 4 : 0; Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: 0.05 } } }
            }
        }
        KeyArea { name: nx.label; onActivated: nx.clicked() }
        MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: nx.clicked() }
    }

    // ── Paso 0 · Portada ──

    Column {
        id: hello
        visible: opacity > 0
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: win.step === 0 ? 0 : -28
        spacing: Theme.space4
        opacity: win.step === 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        Behavior on anchors.horizontalCenterOffset { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }

        // el logo cae y abre ondas, como la gota del arranque: la portada continúa esa escena
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 220; height: win.height < 760 ? 156 : 196
            Repeater {
                model: 3
                Rectangle {
                    id: wave
                    required property int index
                    readonly property real p: win.calm ? 1 : win.stagger(180 + index * 170, 1150)
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 - height / 2 }
                    width: 120 + 230 * p; height: width; radius: width / 2
                    transform: Scale { origin.x: wave.width / 2; origin.y: wave.height / 2; yScale: 0.2 }      // un círculo acostado sobre el agua
                    color: "transparent"
                    border.width: 2; border.color: Theme.textPrimary
                    opacity: 0.5 * p * (1 - p) * 4 * (1 - index * 0.2)
                    visible: opacity > 0.004
                }
            }
            AnuraLogoAnimated {
                id: heroLogo
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
                size: win.height < 760 ? 112 : 144
                idlePulse: true
                active: win.shown && win.step === 0 && !win.leaving
                opacity: win.stagger(0)
                transform: Translate { y: -36 * (1 - win.stagger(0, 700)) }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: heroLogo.replay() }
            }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "Te damos la bienvenida a"; font.pixelSize: 20; font.weight: Font.Medium
            opacity: win.stagger(360); transform: Translate { y: 14 * (1 - win.stagger(360)) }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "AnuraOS"; font.pixelSize: win.height < 760 ? 64 : 80; font.weight: Font.Bold; font.letterSpacing: -1.6
            opacity: win.stagger(460); scale: 0.94 + 0.06 * win.stagger(460, 700)
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "Configura tu escritorio en cuatro pasos. Podrás cambiar estas opciones más adelante."; font.pixelSize: 16; font.weight: Theme.isDark ? Font.Normal : Font.Medium
            color: Qt.alpha(Theme.textPrimary, Theme.isDark ? 0.86 : 0.94)
            opacity: win.stagger(620); transform: Translate { y: 14 * (1 - win.stagger(620)) }
        }
        Item { width: 1; height: Theme.space4 }
        Next {
            anchors.horizontalCenter: parent.horizontalCenter; label: "Empezar"; onClicked: win.step = 1
            opacity: win.stagger(780); transform: Translate { y: 12 * (1 - win.stagger(780)) }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "Saltar configuración"; color: skipMa.containsMouse ? Theme.textPrimary : Qt.alpha(Theme.textPrimary, Theme.isDark ? 0.74 : 0.9); font.weight: Theme.isDark ? Font.Normal : Font.Medium
            opacity: win.stagger(900)
            font.underline: skipMa.containsMouse
            MouseArea { id: skipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.finish(true) }
            KeyArea { name: "Saltar configuración"; radius: Theme.radiusSm; onActivated: win.finish(true) }
        }
    }

    // ── Vista previa viva del escritorio AnuraOS ──
    // refleja en tiempo real el tema, el acento, el fondo y el perfil de cristal elegido
    component MiniDesk: ClippingRectangle {
        id: md
        readonly property real u: width / 480
        function mat(c) {
            if (win.material === "solido") return Qt.alpha(c, 0.96)
            if (win.material === "translucido") return Qt.alpha(c, Math.max(0, c.a - 0.12))
            return c
        }
        radius: Theme.radiusLg
        color: "transparent"
        border.width: 1; border.color: Theme.glassOuterBorder
        Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 640; fillMode: Image.PreserveAspectCrop; asynchronous: true }
        // 3 islas
        Rectangle {
            x: 10 * md.u; y: 8 * md.u; width: 92 * md.u; height: 18 * md.u; radius: height / 2
            color: md.mat(Theme.glassSmoke); border.width: 1; border.color: Theme.glassOuterBorder
            AnuraLogo { x: 7 * md.u; anchors.verticalCenter: parent.verticalCenter; size: Math.max(8, Math.round(10 * md.u)) }
            Rectangle { x: 22 * md.u; anchors.verticalCenter: parent.verticalCenter; width: 40 * md.u; height: 4 * md.u; radius: 2 * md.u; color: Theme.textPrimary; opacity: 0.8 }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: 8 * md.u; width: 74 * md.u; height: 18 * md.u; radius: height / 2
            color: md.mat(Theme.glassSmoke); border.width: 1; border.color: Theme.glassOuterBorder
            Rectangle { anchors.centerIn: parent; width: 34 * md.u; height: 4 * md.u; radius: 2 * md.u; color: Theme.textPrimary; opacity: 0.8 }
        }
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 10 * md.u; y: 8 * md.u; width: 64 * md.u; height: 18 * md.u; radius: height / 2
            color: md.mat(Theme.glassSmoke); border.width: 1; border.color: Theme.glassOuterBorder
            Row {
                anchors.centerIn: parent; spacing: 5 * md.u
                Repeater { model: 4; Rectangle { width: 6 * md.u; height: 6 * md.u; radius: 3 * md.u; color: Theme.textPrimary; opacity: 0.75 } }
            }
        }
        // mini ventana de dos planos con − □ ×
        Rectangle {
            id: mw
            x: 70 * md.u; y: 46 * md.u; width: 300 * md.u; height: 150 * md.u; radius: 12 * md.u
            color: md.mat(Theme.windowSidebar); border.width: 1; border.color: Theme.glassOuterBorder
            Rectangle {
                x: 78 * md.u; y: 1; width: parent.width - x - 1; height: parent.height - 2
                topRightRadius: 11 * md.u; bottomRightRadius: 11 * md.u
                color: md.mat(Theme.windowContent)
            }
            Rectangle { x: 78 * md.u; y: 1; width: 1; height: parent.height - 2; color: Theme.dividerColor }
            Column {
                x: 10 * md.u; y: 26 * md.u; spacing: 6 * md.u
                Rectangle { width: 56 * md.u; height: 9 * md.u; radius: 4.5 * md.u; color: Theme.accentPurple }
                Repeater { model: 4; Rectangle { width: (48 - index * 6) * md.u; height: 5 * md.u; radius: 2.5 * md.u; color: Theme.textSecondary; opacity: 0.6 } }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 8 * md.u; y: 7 * md.u; spacing: 4 * md.u
                Repeater {
                    model: ["window-minimize-symbolic", "window-maximize-symbolic", "window-close-symbolic"]
                    Rectangle {
                        required property string modelData
                        width: 12 * md.u; height: width; radius: width / 2
                        color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                        Icon { anchors.centerIn: parent; themeName: parent.modelData; size: Math.max(6, Math.round(7 * md.u)) }
                    }
                }
            }
            Column {
                x: 92 * md.u; y: 26 * md.u; spacing: 7 * md.u
                Rectangle { width: 110 * md.u; height: 10 * md.u; radius: 5 * md.u; color: Theme.textPrimary; opacity: 0.85 }
                Row {
                    spacing: 7 * md.u
                    Repeater {
                        model: 3
                        Rectangle { width: 60 * md.u; height: 56 * md.u; radius: 8 * md.u; color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder }
                    }
                }
            }
        }
        // mini dock con Inicio y los 4 íconos de AnuraOS
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8 * md.u
            width: dockRow.width + 14 * md.u; height: 30 * md.u; radius: height / 2
            color: md.mat(Theme.glassSmoke); border.width: 1; border.color: Theme.glassOuterBorder
            Row {
                id: dockRow
                anchors.centerIn: parent; spacing: 5 * md.u
                Rectangle {
                    width: 21 * md.u; height: width; radius: 6 * md.u
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentPurple }
                        GradientStop { position: 1; color: Theme.accentPurple }
                    }
                    AnuraLogo { anchors.centerIn: parent; size: Math.max(8, Math.round(13 * md.u)); onAccent: true }
                }
                Repeater {
                    model: ["anura-archivos", "anura-terminal", "anura-tienda", "anura-instalar"]
                    Icon { required property string modelData; themeName: modelData; size: Math.round(21 * md.u) }
                }
            }
        }
    }

    // ── Pasos ──
    Item {
        id: steps
        visible: opacity > 0
        opacity: win.step > 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        anchors.fill: parent
        // en 1366×768 los márgenes de 112 dejaban el contenido debajo de los botones
        anchors.margins: Math.max(44, Math.min(112, (win.height - 620) * 0.24))

        Column {
            id: head
            spacing: Theme.space2
            width: parent.width
            // el título anterior se va y el nuevo entra, siempre hacia el lado al que se avanza
            property int n: 1
            property real off: 0
            transform: Translate { x: head.off }
            SequentialAnimation {
                id: headSwap
                NumberAnimation { target: head; property: "opacity"; to: 0; duration: Motion.press }
                ScriptAction { script: { head.n = Math.max(1, win.step); head.off = 28 * win.stepDir } }
                ParallelAnimation {
                    NumberAnimation { target: head; property: "opacity"; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                    NumberAnimation { target: head; property: "off"; to: 0; duration: Motion.settle; easing.type: Easing.OutCubic }
                }
            }
            Connections { target: win; function onStepChanged() { if (win.step > 0) { if (win.calm) head.n = win.step; else headSwap.restart() } } }
            Txt { width: parent.width; text: "Paso " + head.n + " de 4"; color: Theme.textSecondary; font.weight: Font.Medium }
            Txt { width: parent.width; text: ["", "Elige el estilo de tu escritorio", "Colores y fondo", "Transparencia y rendimiento", "Sonidos del escritorio"][head.n]; font.pixelSize: 40; font.weight: Font.Bold }
            Txt {
                width: parent.width
                text: ["", "Elige la distribución del dock y las ventanas.", "Elige un color de acento y un fondo. El modo claro u oscuro se adapta al fondo.", "Ajusta la transparencia y los efectos según tu equipo.", "Selecciona el botón de reproducción para escuchar una muestra."][head.n]
                visible: text !== ""; color: Theme.textSecondary
            }
        }

        // tarjeta de opción: el mismo vidrio de la interfaz (bisel de 1 px, sin gris sucio)
        component Choice: Rectangle {
            id: ch
            property bool on: false
            property string title
            property string desc
            property bool recommended: false
            default property alias preview: pv.data
            signal picked()
            radius: Theme.radiusLg
            color: Theme.menuGlass
            border.width: on ? 2 : 1
            border.color: on ? Theme.accentPurple : Theme.glassOuterBorder
            scale: chMa.pressed ? 0.98 : chMa.containsMouse ? 1.01 : 1
            Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.002 } }
            Behavior on border.color { ColorAnimation { duration: Motion.fast } }
            Rectangle { anchors.fill: parent; anchors.margins: ch.border.width; radius: ch.radius - ch.border.width; color: "transparent"; border.width: 1; border.color: Theme.glassBevel }
            Item { id: pv; x: Theme.space3; y: Theme.space3; width: parent.width - Theme.space6; height: parent.height * 0.55 }
            Row {
                x: Theme.space4; y: pv.y + pv.height + Theme.space3
                spacing: Theme.space2
                Txt { width: implicitWidth; text: ch.title; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
                Rectangle {
                    visible: ch.recommended; anchors.verticalCenter: parent.verticalCenter
                    width: rl.implicitWidth + Theme.space4; height: 22; radius: 11; color: Theme.accentPurple
                    Txt { id: rl; anchors.centerIn: parent; width: implicitWidth; text: "Recomendado"; color: "white"; font.pixelSize: Theme.labelSize }
                }
            }
            Txt {
                x: Theme.space4; y: pv.y + pv.height + 44
                width: parent.width - Theme.space6
                text: ch.desc; color: Theme.textSecondary
                wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
            }
            Rectangle {
                x: parent.width - 14; y: -10
                width: 24; height: 24; radius: 12; color: Theme.accentPurple
                scale: ch.on ? 1 : 0
                Behavior on scale { SpringAnimation { spring: 6; damping: 0.35; epsilon: 0.005 } }
                Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 12; color: "white" }
            }
            MouseArea { id: chMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
            KeyArea { name: ch.title + ". " + ch.desc; role: Accessible.RadioButton; checked: ch.on; onActivated: ch.picked() }
        }

        component Pill: Rectangle {
            id: pil
            property bool on
            property string label
            signal clicked()
            width: pl.implicitWidth + Theme.space6 * 2; height: 40; radius: 20
            color: on ? Theme.tonalContainer : Theme.menuGlass
            border.width: on ? 0 : 1; border.color: Theme.glassOuterBorder
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Txt { id: pl; anchors.centerIn: parent; width: implicitWidth; text: parent.label; color: parent.on ? Theme.inkOnTonal : Theme.textPrimary; font.weight: Font.Medium }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pil.clicked() }
            KeyArea { name: pil.label; role: Accessible.RadioButton; checked: pil.on; onActivated: pil.clicked() }
        }

        // desplazamiento direccional: entra desde ±28 px según el sentido y sale hacia el otro lado
        component StepPane: Item {
            property int n
            visible: opacity > 0
            opacity: win.step === n ? 1 : 0
            x: win.step === n ? 0 : (n > win.step ? 28 : -28)
            y: head.height + Theme.space6 * 2
            width: parent.width
            height: parent.height - y - 80
            Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
        }

        // Paso 1 · apariencia y perfil
        StepPane {
            id: p1
            n: 1
            Column {
                width: parent.width
                spacing: Theme.space6
                Row {
                    spacing: Theme.space6
                    readonly property real cw: (parent.width - spacing * 3) / 4
                    Repeater {
                        model: [["anura", "AnuraOS", "Dock flotante y ventanas libres. Una distribución familiar."], ["grande", "Dock grande", "Íconos más grandes para monitores amplios o a distancia."],
                                ["mosaico", "Mosaico", "Las ventanas se distribuyen en la pantalla sin superponerse."], ["minimal", "Minimal", "El dock y los widgets se ocultan mientras trabajas."]]
                        Choice {
                            required property var modelData
                            required property int index
                            opacity: win.part(index); transform: Translate { y: 20 * (1 - win.part(index)) }
                            width: parent.cw; height: Math.min(280, p1.height - 190)
                            on: win.layout === modelData[0]; title: modelData[1]; desc: modelData[2]; recommended: modelData[0] === "anura"
                            onPicked: win.pick("layout", modelData[0])
                            ClippingRectangle {
                                id: pvBox
                                anchors.fill: parent; radius: Theme.radiusMd; color: "transparent"
                                Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                component Bit: Rectangle { color: Theme.glassSmoke; border.width: 1; border.color: Theme.glassOuterBorder }
                                component MiniWin: Rectangle {
                                    radius: 6; color: Theme.windowContent; border.width: 1; border.color: Theme.glassOuterBorder
                                    Rectangle { x: 6; y: 6; width: parent.width * 0.4; height: 4; radius: 2; color: Theme.accentPurple }
                                    Rectangle { x: 6; y: 16; width: parent.width - 12; height: 3; radius: 1.5; color: Theme.textSecondary; opacity: 0.45 }
                                    Rectangle { x: 6; y: 24; width: parent.width * 0.6; height: 3; radius: 1.5; color: Theme.textSecondary; opacity: 0.45 }
                                }
                                Bit { x: 8; y: 8; width: 54; height: 12; radius: 6 }
                                Bit { anchors.horizontalCenter: parent.horizontalCenter; y: 8; width: 44; height: 12; radius: 6 }
                                Bit { anchors.right: parent.right; anchors.rightMargin: 8; y: 8; width: 40; height: 12; radius: 6 }
                                // ventanas: libre en el centro, repartidas en mosaico o más grande sin el dock
                                readonly property string st: modelData[0]
                                readonly property real topY: 28
                                readonly property real free: height - topY - (pvBox.st === "minimal" ? 14 : pvBox.st === "grande" ? 40 : 32)
                                MiniWin { visible: pvBox.st !== "mosaico"; x: parent.width * (pvBox.st === "minimal" ? 0.1 : 0.22); y: pvBox.topY; width: parent.width - x * 2; height: pvBox.free }
                                MiniWin { visible: pvBox.st === "mosaico"; x: 8; y: pvBox.topY; width: parent.width / 2 - 11; height: pvBox.free }
                                Repeater {
                                    model: pvBox.st === "mosaico" ? 2 : 0
                                    MiniWin { required property int index; x: parent.width / 2 + 3; width: parent.width / 2 - 11; height: (pvBox.free - 6) / 2; y: pvBox.topY + index * (height + 6) }
                                }
                                // dock: tamaño real de cada estilo; en Minimal solo la marca del borde
                                Bit {
                                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                                    anchors.bottomMargin: pvBox.st === "minimal" ? 5 : 8
                                    width: pvBox.st === "minimal" ? 30 : pvBox.st === "grande" ? parent.width * 0.62 : parent.width * 0.44
                                    height: pvBox.st === "minimal" ? 4 : pvBox.st === "grande" ? 24 : 16; radius: height / 2
                                    Row {
                                        visible: pvBox.st !== "minimal"; anchors.centerIn: parent; spacing: pvBox.st === "grande" ? 6 : 5
                                        Repeater { model: 6; Rectangle { width: pvBox.st === "grande" ? 14 : 8; height: width; radius: width * 0.28; color: index === 0 ? Theme.accentPurple : Theme.textPrimary; opacity: index === 0 ? 1 : 0.55 } }
                                    }
                                }
                            }
                        }
                    }
                }
                Txt { width: parent.width; text: "Perfil de uso"; font.weight: Font.DemiBold }
                Row {
                    spacing: Theme.space3
                    Repeater {
                        model: [["trabajo", "Trabajo y estudio"], ["gaming", "Gaming"], ["completo", "Completo"]]
                        Pill { required property var modelData; on: win.profile === modelData[0]; label: modelData[1]; onClicked: win.pick("profile", modelData[0]) }
                    }
                }
                Txt { width: parent.width; text: Pins.profileText[win.profile] ?? ""; color: Qt.alpha(Theme.textPrimary, 0.82) }
            }
        }

        // Paso 2 · colores y fondo: grilla 3×2 con los 6 fondos oficiales (arriba de noche, abajo de día) + vista previa viva
        StepPane {
            id: p2
            n: 2
            readonly property var official: [["lago-noche", "Lago Noche"], ["ondas-noche", "Ondas Noche"], ["horizonte-noche", "Horizonte Noche"],
                                             ["lago-dia", "Lago Día"], ["ondas-dia", "Ondas Día"], ["horizonte-dia", "Horizonte Día"]]
            Column {
                id: p2left
                width: parent.width * 0.5
                spacing: Theme.space4
                Row {
                    spacing: Theme.space3
                    // acentos con un anillo de selección que se desliza con rebote
                    Item {
                        width: accRow.width; height: 44
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            id: accRing
                            readonly property int idx: Theme.accents.findIndex(a => Qt.colorEqual(a, Theme.accentPurple))
                            visible: idx >= 0
                            x: idx * (44 + accRow.spacing) - 4; y: -4
                            width: 52; height: 52; radius: 26
                            color: "transparent"; border.width: 2; border.color: Theme.textPrimary
                            Behavior on x { SpringAnimation { spring: 5.5; damping: 0.32; epsilon: 0.1 } }
                        }
                        Row {
                            id: accRow
                            spacing: Theme.space3
                            Repeater {
                                model: Theme.accents
                                Rectangle {
                                    required property string modelData
                                    width: 44; height: 44; radius: 22; color: modelData
                                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3)
                                    scale: am.pressed ? 0.9 : am.containsMouse ? 1.06 : 1
                                    Behavior on scale { SpringAnimation { spring: 5; damping: 0.35; epsilon: 0.005 } }
                                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.setAccent(modelData) }
                                }
                            }
                        }
                    }
                    Item { width: Theme.space4; height: 1 }
                    // selector Oscuro / Claro: el fondo pasa a su pareja día/noche (Wallpaper.pairs)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 196; height: 40; radius: 20
                        color: Theme.menuGlass; border.width: 1; border.color: Theme.glassOuterBorder
                        Rectangle {
                            x: Theme.isDark ? 3 : parent.width / 2 + 0; y: 3
                            width: parent.width / 2 - 3; height: parent.height - 6; radius: height / 2
                            color: Theme.accentPurple
                            Behavior on x { SpringAnimation { spring: 5; damping: 0.38; epsilon: 0.1 } }
                        }
                        Row {
                            anchors.fill: parent
                            Repeater {
                                model: [["Oscuro", true], ["Claro", false]]
                                Item {
                                    required property var modelData
                                    width: 98; height: 40
                                    Txt { anchors.centerIn: parent; width: implicitWidth; text: modelData[0]; font.weight: Font.Medium
                                          color: Theme.isDark === modelData[1] ? "white" : Theme.textPrimary }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ThemeFade.set(modelData[1]) }
                                }
                            }
                        }
                    }
                }
                Grid {
                    columns: 3
                    spacing: Theme.space3
                    readonly property real cw: (p2left.width - spacing * 2) / 3
                    Repeater {
                        model: p2.official
                        ClippingRectangle {
                            id: wt
                            required property var modelData
                            required property int index
                            opacity: win.part(index); transform: Translate { y: 20 * (1 - win.part(wt.index)) }
                            readonly property string path: Wallpaper.assetsDir + "/" + modelData[0] + ".jpg"
                            readonly property bool on: Wallpaper.baseName(Wallpaper.source) === modelData[0]
                            width: parent.cw
                            // en pantallas bajas (VM 922 px) las dos filas no deben llegar al pie
                            height: Math.min(width * 0.56, (p2.height - 64 - Theme.space4 * 2) / 2)
                            radius: Theme.radiusMd; color: "transparent"
                            border.width: on ? 3 : 1; border.color: on ? Theme.accentPurple : Theme.glassOuterBorder
                            scale: wm.pressed ? 0.97 : wm.containsMouse ? 1.015 : 1
                            Behavior on scale { SpringAnimation { spring: 5; damping: 0.4; epsilon: 0.002 } }
                            Image { anchors.fill: parent; source: Paths.url(wt.path); sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle {
                                anchors { left: parent.left; bottom: parent.bottom; margins: Theme.space2 }
                                width: wl.implicitWidth + Theme.space3 * 2; height: 24; radius: 12
                                color: Qt.rgba(12/255, 15/255, 24/255, 0.55)
                                Txt { id: wl; anchors.centerIn: parent; width: implicitWidth; text: wt.modelData[1]; color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                            }
                            MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.set(wt.path) }
                        }
                    }
                }
            }
            MiniDesk {
                x: parent.width * 0.5 + Theme.space6 * 2
                width: Math.min(parent.width * 0.5 - Theme.space6 * 2, (p2.height - Theme.space6) * 480 / 300)
                height: width * 300 / 480
                anchors.verticalCenter: p2left.verticalCenter
            }
        }

        // Paso 3 · material (cada tarjeta muestra el escritorio con ese cristal)
        StepPane {
            id: p3
            n: 3
            Row {
                spacing: Theme.space6
                readonly property real cw: (parent.width - spacing * 2) / 3
                Repeater {
                    model: [["glass", "Equilibrado", "Transparencia moderada en las ventanas.", 0.25],
                            ["translucido", "Sutil", "Mayor transparencia en todo el escritorio.", 0.5],
                            ["solido", "Sólido", "Sin transparencia. Mejor rendimiento y menor consumo de batería.", 0.92]]
                    Choice {
                        required property var modelData
                        required property int index
                        opacity: win.part(index); transform: Translate { y: 20 * (1 - win.part(index)) }
                        width: parent.cw; height: Math.min(340, p3.height)
                        on: win.material === modelData[0]; title: modelData[1]; desc: modelData[2]; recommended: modelData[0] === "glass"
                        // se aplica al momento (antes solo se guardaba): Equilibrado, Sutil o Sólido
                        onPicked: { win.material = modelData[0]; Prefs.set("glass", ({ glass: "liquid", translucido: "sutil", solido: "solido" })[modelData[0]]) }
                        ClippingRectangle {
                            anchors.fill: parent; radius: Theme.radiusMd; color: "transparent"
                            Image { anchors.fill: parent; source: Paths.url(Wallpaper.source); sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            Rectangle {
                                anchors.centerIn: parent; width: parent.width * 0.6; height: parent.height * 0.6; radius: Theme.radiusMd
                                color: Qt.alpha(Theme.glassBase, modelData[3]); border.width: 1; border.color: Theme.glassOuterBorder
                                Rectangle { anchors.fill: parent; anchors.margins: 1; radius: Theme.radiusMd - 1; color: "transparent"; border.width: 1; border.color: Theme.glassBevel }
                                Rectangle { x: 12; y: 12; width: 40; height: 8; radius: 4; color: Theme.accentPurple }
                                Rectangle { x: 12; y: 30; width: parent.width - 24; height: 6; radius: 3; color: Theme.textSecondary; opacity: 0.5 }
                                Rectangle { x: 12; y: 44; width: parent.width * 0.6; height: 6; radius: 3; color: Theme.textSecondary; opacity: 0.5 }
                            }
                        }
                    }
                }
            }
        }

        // Paso 4 · sonidos (al elegir o escuchar, el botón late con la muestra)
        StepPane {
            n: 4
            Column {
                width: parent.width
                spacing: Theme.space6
                Grid {
                    columns: 4
                    spacing: Theme.space6
                    readonly property real cw: (parent.width - spacing * 3) / 4
                    Repeater {
                        model: [["original", "Original", "Campanas de cristal suaves."], ["cristal", "Cristal", "Campanas brillantes y claras."],
                                ["zen", "Zen", "Kalimba y madera, tono sereno."], ["espacial", "Espacial", "Sintetizadores con eco."],
                                ["minimo", "Mínimo", "Toques cortos y sutiles."], ["burbujas", "Burbujas", "Burbujas de agua, tono ligero."],
                                ["piano", "Piano", "Notas de piano suaves."], ["synthwave", "Synthwave", "Estilo ochentero y enérgico."]]
                        Rectangle {
                            id: sc
                            required property var modelData
                            required property int index
                            opacity: win.part(index); transform: Translate { y: 20 * (1 - win.part(sc.index)) }
                            readonly property bool on: win.sound === modelData[0]
                            width: parent.cw; height: 80; radius: Theme.radiusMd
                            color: Theme.menuGlass
                            border.width: on ? 2 : 1; border.color: on ? Theme.accentPurple : Theme.glassOuterBorder
                            Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                            Rectangle { anchors.fill: parent; anchors.margins: sc.border.width; radius: sc.radius - sc.border.width; color: "transparent"; border.width: 1; border.color: Theme.glassBevel }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.pick("sound", sc.modelData[0]); beat.restart() } }
                            Rectangle {
                                id: play
                                x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                                width: 40; height: 40; radius: 20
                                color: sc.on ? Theme.tonalContainer : Theme.pressTint
                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                                Icon { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; themeName: "media-playback-start-symbolic"; size: 16; color: sc.on ? Theme.inkOnTonal : Theme.textPrimary }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.pick("sound", sc.modelData[0]); win.preview(sc.modelData[0]); beat.restart() } }
                                SequentialAnimation {
                                    id: beat
                                    NumberAnimation { target: play; property: "scale"; to: 1.18; duration: Motion.press; easing.type: Easing.OutQuad }
                                    NumberAnimation { target: play; property: "scale"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack }
                                }
                            }
                            Column {
                                anchors { left: play.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                                Txt { width: parent.width; text: sc.modelData[1]; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
                                Txt { width: parent.width; text: sc.modelData[2]; color: Theme.textSecondary; elide: Text.ElideRight }
                            }
                        }
                    }
                }
                Pill {
                    anchors.horizontalCenter: parent.horizontalCenter
                    label: "Continuar sin sonidos"; on: win.sound === "ninguno"
                    onClicked: win.pick("sound", "ninguno")
                }
            }
        }

        // pie
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            width: bl.implicitWidth + Theme.space6 * 2; height: 46; radius: 23
            color: Theme.menuGlass; border.width: 1; border.color: Theme.glassOuterBorder
            Txt { id: bl; anchors.centerIn: parent; width: implicitWidth; text: "Atrás"; font.weight: Font.Medium }
            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.step-- }
            KeyArea { name: "Atrás"; onActivated: win.step-- }
        }
        // avance: cuatro tramos que se llenan; los ya vistos se tocan para volver
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            spacing: Theme.space2
            Repeater {
                model: 4
                Item {
                    id: seg
                    required property int index
                    readonly property bool past: win.step > index + 1
                    width: 48; height: 46
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: segMa.containsMouse && seg.past ? 6 : 4; radius: height / 2
                        color: Theme.surfaceHighest
                        Behavior on height { NumberAnimation { duration: Motion.fast } }
                        Rectangle {
                            height: parent.height; radius: height / 2; color: Theme.accentPurple
                            width: win.step > seg.index ? parent.width : 0
                            Behavior on width { NumberAnimation { duration: Motion.settle; easing.type: Easing.OutCubic } }
                        }
                    }
                    MouseArea { id: segMa; anchors.fill: parent; enabled: seg.past; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.step = seg.index + 1 }
                }
            }
        }
        Next {
            anchors { right: parent.right; bottom: parent.bottom }
            label: win.step < 4 ? "Siguiente" : "Ir al escritorio"
            arrow: win.step < 4
            onClicked: win.step < 4 ? win.step++ : win.finish()
        }
    }
    }
}
