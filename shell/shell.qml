//@ pragma UseQApplication
//@ pragma IconTheme WhiteSur-dark
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "theme"
import "components"

import "modules/bar"
import "modules/dock"
import "modules/background"
import "modules/launcher"
import "modules/popovers"
import "modules/ribbit"
import "modules/osd"
import "modules/clipboard"
import "modules/control"
import "modules/keys"
import "modules/switcher"
import "modules/desktop"
import "modules/wallpaper"
import "modules/capture"
import "modules/polkit"
import "modules/setup"
import "modules/apps"
import "modules/lock"
import "services"

// AnuraOS v2 · shell Tonal Translúcido
// Ejecutar:  qs -p ~/AnuraOS/shell/shell.qml
// Demo de RibbitOrb y tema:  ANURA_DEMO=1 qs -p ~/AnuraOS/shell/shell.qml
ShellRoot {
    id: shellRoot

    property bool showDemo: Quickshell.env("ANURA_DEMO") === "1"

    // Overlay abierto (uno a la vez). La fuente de verdad es services/Overlays.qml,
    // para que barra, dock y overlays lo lean y lo cambien sin pasar por aquí.
    readonly property string activeOverlay: Overlays.active

    // Al actualizar AnuraOS sus archivos cambian con el escritorio abierto y Quickshell se recarga: sin su cartel en
    // inglés («Config reload failed»). Si la recarga cae a medio copiar, sigue el escritorio de antes y se reintenta.
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(error) { Quickshell.inhibitReloadPopup(); if (reloadAgain.left > 0) reloadAgain.restart() }
    }
    Timer { id: reloadAgain; property int left: 5; interval: 4000; onTriggered: { left--; Quickshell.reload(false) } }

    // qs -p ~/AnuraOS/shell/shell.qml ipc call theme toggle | dark | light
    IpcHandler {
        target: "theme"
        function toggle(): void { ThemeFade.toggle() }
        function dark(): void { ThemeFade.set(true) }
        function light(): void { ThemeFade.set(false) }
    }

    // Una ventana recién abierta siempre recibe el teclado. Al cerrarse un overlay (la bienvenida, el lanzador…)
    // Hyprland le devolvía el foco a la capa del escritorio, y desde ahí las ventanas nuevas se abrían sin él:
    // no se podía escribir en LibreWolf ni en la Tienda hasta volver a abrirlas.
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "openwindow") return
            newWin.address = ev.data.split(",")[0]; newWin.restart()
        }
    }
    Timer {
        id: newWin
        property string address: ""
        interval: 120
        // solo si ninguna ventana tiene el foco y no hay un overlay esperando texto
        onTriggered: if (Overlays.active === "" && !ToplevelManager.toplevels.values.some(t => t.activated))
            Hyprland.dispatch("hl.dsp.focus({ window = 'address:0x" + address + "' })")
    }

    // Fondo de pantalla en cada monitor (capa Background)
    Variants {
        model: Quickshell.screens
        Background {
            required property var modelData
            screen: modelData
        }
    }

    // Fundido del cambio de modo oscuro ↔ claro (ThemeFade): la foto de cada monitor, encima de todo,
    // sin recibir clics; solo existe durante el medio segundo del fundido (se crea mientras se toma la foto)
    LazyWindow { wanted: ThemeFade.busy; Variants {
        model: Quickshell.screens
        PanelWindow {
            id: fadeWin
            required property var modelData
            screen: modelData
            visible: ThemeFade.showing
            WlrLayershell.namespace: "anura-tema"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}
            Image {
                anchors.fill: parent
                source: ThemeFade.showing ? ThemeFade.shotOf(fadeWin.modelData.name) : ""
                cache: false
                smooth: false
                opacity: ThemeFade.fade
            }
        }
    } }

    // Cortina de bloqueo (una sola, en el primer monitor)
    LockCurtain { screen: Quickshell.screens[0] }
    // Fusión Anura al iniciar la sesión: una sola vez por sesión (si el shell se reinicia no se repite);
    // en el primer inicio no, porque la bienvenida ya es la presentación y la taparía
    LazyLoader {
        id: intro
        active: false
        onActiveChanged: if (!active) Qt.callLater(gc)
        FusionIntro { screen: Quickshell.screens[0]; onDone: { Fusion.introRunning = false; intro.active = false } }
    }
    Process {
        running: true
        command: ["sh", "-c", 'f="${XDG_RUNTIME_DIR:-/tmp}/anura-intro"; [ -e "$f" ] && exit 0; : > "$f"; echo si']
        stdout: StdioCollector { onStreamFinished: {
                if (this.text.trim() === "si" && Prefs.unlockAnim && !shellRoot.setupNeeded) { Fusion.introRunning = true; intro.active = true }
                else if (shellRoot.setupNeeded) Fusion.holdChrome = true
                else Fusion.chrome = 1
            } }
    }
    LazyLoader {
        active: Prefs.scaleSecs > 0 || Monitors.secs > 0
        onActiveChanged: if (!active) Qt.callLater(gc)
        ScaleConfirm { screen: Quickshell.screens[0] }
    }

    // Dock flotante en cada monitor
    Variants {
        model: Quickshell.screens
        Dock {
            required property var modelData
            screen: modelData
            onRibbitRequested: Overlays.toggle("ribbit-capsule")
            onLauncherRequested: Overlays.toggle("launcher")
        }
    }

    // Barra superior en cada monitor
    Variants {
        model: Quickshell.screens
        TopBar {
            required property var modelData
            screen: modelData
            onLauncherRequested: Overlays.toggle("launcher")
            onPopoverRequested: name => {
                // red y Bluetooth comparten panel: cada ícono abre su pestaña
                if (name === "network" || name === "bluetooth") { Overlays.network(name === "bluetooth" ? 1 : 0); return }
                Overlays.toggle({ audio: "volume", battery: "control", notifications: "control", power: "session", calendar: "dashboard" }[name] ?? name)
            }
        }
    }

    // ── Overlays (uno a la vez: services/Overlays.qml) ──
    LazyOverlay { name: "launcher"; Launcher {} }
    LazyOverlay { name: "volume"; VolumePopover {} }
    LazyOverlay { name: "gamepanel"; GamePanel {} }
    LazyOverlay { name: "music"; MusicPopover {} }
    LazyOverlay { name: "network"; NetworkPopover {} }
    LazyOverlay { name: "control"; ControlCenter {} }
    LazyOverlay { name: "dashboard"; IslandDashboard {} }
    LazyOverlay { name: "session"; SessionMenu {} }
    LazyOverlay { name: "desktop-menu"; DesktopMenu {} }
    LazyOverlay { name: "widgets"; WidgetPicker {} }
    LazyOverlay { name: "wallpapers"; WallpaperPicker {} }
    // la captura se crea al pedirla (Impr Pant) y no al abrirse: primero congela la pantalla
    LazyOverlay { id: captureLoader; name: "capture"; Capture {} }
    LazyLoader { active: Stickies.count > 0; PinLayer {} }      // recortes fijados: la capa existe solo si hay alguno
    Connections {
        target: Overlays
        function onCaptureRequested() { if (!captureLoader.active) captureLoader.keep = true }   // al crearse, arranca solo
    }
    PolkitDialog {}
    // Ventanas pesadas y de uso ocasional: se crean al abrirlas y se liberan 20 s después de cerrarlas
    // (ahorra memoria y arranque; antes vivían siempre aunque nunca se abrieran).
    property bool setupNeeded: false
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/setup.json"
        printErrors: false
        onLoadFailed: shellRoot.setupNeeded = true
    }
    LazyLoader { id: setupL; active: shellRoot.setupNeeded || Overlays.active === "setup"; onActiveChanged: if (!active) Qt.callLater(gc); Setup {} }
    LazyLoader {
        id: persL
        onActiveChanged: if (!active) Qt.callLater(gc)
        Personalizar { onVisibleChanged: if (!visible) persOff.restart() }
    }
    Timer { id: persOff; interval: 8000; onTriggered: if (persL.item && !persL.item.visible) { if (persL.item.working) restart(); else persL.active = false } }
    LazyLoader {
        id: storeL
        onActiveChanged: if (!active) Qt.callLater(gc)
        Store { onVisibleChanged: if (!visible) storeOff.restart() }
    }
    Timer { id: storeOff; interval: 8000; onTriggered: if (storeL.item && !storeL.item.visible) storeL.active = false }
    LazyLoader {
        id: clipsL
        onActiveChanged: if (!active) Qt.callLater(gc)
        ClipsWindow { onVisibleChanged: if (!visible) clipsOff.restart() }
    }
    Timer { id: clipsOff; interval: 3000; onTriggered: if (clipsL.item && !clipsL.item.visible) clipsL.active = false }
    LazyLoader {
        id: anrL
        onActiveChanged: if (!active) Qt.callLater(gc)
        Anr { onShownChanged: if (!shown) anrOff.restart() }
    }
    Timer { id: anrOff; interval: 3000; onTriggered: if (anrL.item && !anrL.item.shown) anrL.active = false }
    Connections {
        target: Overlays
        function onAppRequested(name, page) {
            // una ventana oculta se crea de nuevo: si la cerró Hyprland (Super+Q, Alt+F4),
            // Quickshell ya no podía volver a mostrarla y abrirla otra vez no hacía nada
            if (name === "store") { storeOff.stop(); if (storeL.item && !storeL.item.visible) storeL.active = false; storeL.active = true; storeL.item.show(page) }
            else if (name === "clips") { clipsOff.stop(); if (clipsL.item && !clipsL.item.visible) clipsL.active = false; clipsL.active = true; clipsL.item.show(page) }
            else { persOff.stop(); if (persL.item && !persL.item.visible) persL.active = false; persL.active = true; persL.item.show(page) }
        }
        function onActiveChanged() {
            if (Overlays.active !== "setup" && setupL.item) { shellRoot.setupNeeded = false; if (Fusion.holdChrome) Fusion.reveal() }
        }
    }
    FileView {
        id: metRibbit
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/ribbit-welcome-seen"
        onLoaded: Overlays.ribbitMet = true
        onLoadFailed: Overlays.ribbitMet = false
        printErrors: false
    }

    // Escritorio: papelera y widgets en la pantalla principal
    DeskGrid { screenRef: Quickshell.screens[0] }
    LazyLoader { active: Prefs.deskTrash; TrashIcon { screenRef: Quickshell.screens[0] } }
    DesktopIcons { screenRef: Quickshell.screens[0] }
    // tema de las apps GTK al día con el modo claro u oscuro
    readonly property var gtkSync: GtkSync
    // avisos de batería, cargador, memorias USB y espacio en disco
    readonly property var avisos: Avisos
    // Modo Juego automático con juegos en pantalla completa
    readonly property var gameWatch: GameWatch
    readonly property var archivosAvisos: ArchivosAvisos
    readonly property var equalizer: Equalizer
    // aviso de actualizaciones pendientes
    readonly property var updateWatch: UpdateWatch
    readonly property var monitorWatch: Monitors
    // recorta al personaje del fondo al elegirlo, no al bloquear: la hora ya sale detrás desde el primer cuadro
    readonly property var depth: Depth
    Variants {
        model: Desk.widgets.map(w => w.id)
        DeskWidget {
            required property string modelData
            wid: modelData
            screenRef: Quickshell.screens[0]
        }
    }
    // orden MRU del selector de ventanas incluso cuando Switcher está descargado de memoria
    property var switcherMru: []
    // Hyprland avisa de una ventana recién abierta antes de que exista su lado de Wayland: solo con ese aviso quedaba
    // última y no primera, y Alt+Tab saltaba a la equivocada
    // el aviso sale lo actives desde donde lo actives: sin barra ni dock hay que saber cómo volver
    Connections { target: Desk; function onZenChanged() {
        if (Desk.zen) Notifs.toast("Modo Zen activado", "Haz clic aquí o presiona Super + Mayús + Z para salir", "view-fullscreen-symbolic", { tap: () => { Desk.zen = false } })
        else Notifs.toast("Modo Zen desactivado", "Se restauraron la barra, el dock y los widgets", "view-restore-symbolic")
    } }
    Connections { target: ToplevelManager; function onActiveToplevelChanged() { shellRoot.used(ToplevelManager.activeToplevel) } }
    Connections { target: Hyprland; function onActiveToplevelChanged() { shellRoot.used(Hyprland.activeToplevel?.wayland) } }
    function used(t) {
        if (t) shellRoot.switcherMru = [t].concat(shellRoot.switcherMru.filter(x => x !== t && ToplevelManager.toplevels.values.includes(x))).slice(0, 50)
    }
    LazyOverlay { name: "keys"; KeysSheet {} }
    // Super + Tab: el mismo carrusel de Alt + Tab, pero queda abierto hasta elegir
    LazyOverlay { name: "overview"; Switcher { name: "overview"; sticky: true; mru: shellRoot.switcherMru } }
    LazyOverlay { name: "quicklook"; QuickLook { path: Overlays.lookPath } }
    LazyOverlay { name: "boveda"; VaultPopover {} }                               // carpeta cifrada con contraseña
    LazyOverlay { name: "acople"; SnapPicker {} }                                 // zonas de acople (Super+Z)
    LazyOverlay { name: "convert"; ConvertPopover {} }                            // convertir o achicar fotos, videos y audio
    LazyOverlay { name: "companion"; CompanionPopover {} }                        // el celular por QR: archivos, texto y música
    LazyOverlay { name: "share"; SharePopover { path: Overlays.sharePath } }   // un archivo al celular por QR
    LazyLoader {
        id: switcherL
        onActiveChanged: if (!active) Qt.callLater(gc)
        Switcher { mru: shellRoot.switcherMru }
    }
    Timer { id: switcherOff; interval: 8000; onTriggered: if (Overlays.active !== "switcher") switcherL.active = false }
    Connections {
        target: Overlays
        function onActiveChanged() {
            if (Overlays.active === "switcher") switcherOff.stop()
            else if (switcherL.active) switcherOff.restart()
        }
    }
    // Super+H: con las minimizadas a la vista, una barra lo dice y permite traerlas todas
    LazyLoader { id: minBar; active: false; MinimizedBar {} }
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (ev.name === "activespecial") minBar.active = ev.data.indexOf("special:minimizadas") === 0 }
    }
    LazyOverlay { name: "ribbit-capsule"; RibbitCapsule {} }
    LazyOverlay { name: "ribbit-panel"; RibbitPanel {} }
    LazyOverlay { name: "ribbit-welcome"; ahead: Overlays.setupEnding && !Overlays.ribbitMet; RibbitWelcome {} }
    LazyOverlay { name: "clipboard"; ClipboardPopover {} }
    LazyOverlay { name: "emoji"; EmojiPicker {} }
    LazyWindow { wanted: OsdState.pill; Osd {} }
    Toast {}
    ResizeChip {}
    StatusChip { id: statusChip }
    CursorLocator { id: cursorLocator }

    // qs -p ~/AnuraOS/shell/shell.qml ipc call overlay toggle launcher
    IpcHandler {
        target: "overlay"
        function toggle(name: string): void { Overlays.toggle(name) }
        function open(name: string): void { Overlays.open(name) }
        function close(): void { Overlays.close() }
        function shut(name: string): void { if (Overlays.active === name) Overlays.close() }
        function active(): string { return Overlays.active }     // cuál está abierto ("" si ninguno); lo usan las pruebas
        // tecla Super suelta: abre el lanzador si está permitido en Personalizar
        function superKey(): void { if (Prefs.superLauncher) Overlays.toggle("launcher") }
    }
    // qs … ipc call wallpaper set /ruta/imagen.png   (lo usa «Usar como fondo» de Archivos)
    // qs … ipc call desk clean   (Super + Mayús + D: muestra solo el fondo; otra vez los trae de vuelta)
    IpcHandler {
        target: "desk"
        function clean(): void { Desk.clean = !Desk.clean }
        // foto o carpeta para el widget Foto; lo agrega si no estaba
        function photo(path: string): void { Desk.setOpt("photo", "path", path); if (!Desk.has("photo")) Desk.toggle("photo"); Desk.showTop("photo") }
        // cambia toda la mesa de widgets (lo usan las Actividades)
        function profile(name: string): string { return Desk.applyProfile(name) ? "ok" : "no existe" }
        function zen(): void {
            Desk.zen = !Desk.zen
        }
    }
    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { Wallpaper.pick(path) }
        // fondo animado: ipc call wallpaper video <ruta> (Archivos › «Usar como fondo animado») / wallpaper image
        function video(path: string): void { VideoWall.use(path) }
        function image(): void { VideoWall.stop() }
    }
    IpcHandler {
        target: "ribbit"
        function ask(text: string): void { Ribbit.send(text); Overlays.open("ribbit-panel") }
        function welcome(): void { Overlays.open("ribbit-welcome") }
        function translate(text: string): void { Ribbit.translate(text) }
        // un archivo para leer (Archivos › «Preguntar a Ribbit»); con tarea la hace al tiro
        function file(path: string): void { Doc.open(path, "") }
        function summary(path: string): void { Doc.open(path, "Resume este archivo") }
        // hablarle: abre la cápsula con el micrófono encendido; de nuevo, termina
        function voice(): void { Ribbit.listen() }
        function screen(): void { Doc.screen("Resume lo que hay aquí") }
        // para las pruebas: qué cara tiene y qué fue lo último que dijo
        function status(): string { const n = Ribbit.messages.count; return JSON.stringify({ busy: Ribbit.busy || Doc.reading, bpm: Math.round(60 / Beat.period), trust: +Beat.trust.toFixed(2), face: Ribbit.orbState, stage: Ribbit.stage, file: Doc.name, n: n, last: n ? Ribbit.messages.get(n - 1).text : "" }) }
    }

    // Panel de prueba de RibbitOrb y del cambio oscuro/claro
    LazyLoader {
        active: shellRoot.showDemo
        PanelWindow {
            id: win
            anchors { top: true; right: true }
            margins { top: Theme.barMargin * 2 + Theme.barHeight; right: Theme.barMargin }
            implicitWidth: 360
            implicitHeight: card.implicitHeight
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "anura-demo"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Rectangle {
                id: card
                anchors.fill: parent
                implicitHeight: col.implicitHeight + 48
                radius: Theme.radiusLg
                color: Theme.glassBase
                border.width: 1
                border.color: Theme.borderSpecular
                Behavior on color { ColorAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

                ColumnLayout {
                    id: col
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Text {
                            Layout.fillWidth: true
                            text: "Ribbit AI"
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            font { family: Theme.fontUi; pixelSize: Theme.titleSize; weight: Font.DemiBold }
                            color: Theme.textPrimary
                        }
                        // Alternar oscuro / claro
                        Rectangle {
                            Layout.preferredWidth: 96; Layout.preferredHeight: 36
                            radius: Theme.radiusFull
                            color: Theme.glassElevated
                            border.width: 1; border.color: Theme.borderSpecular
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: Theme.isDark ? "Oscuro" : "Claro"
                                font { family: Theme.fontUi; pixelSize: Theme.bodySize; weight: Font.Medium }
                                color: Theme.textPrimary
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ThemeFade.toggle() }
                        }
                    }

                    // Orbe principal + tamaños de referencia
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 24
                        RibbitOrb { id: orb; size: 112; interactive: true }
                        ColumnLayout {
                            spacing: 8
                            RibbitOrb { size: Theme.orbIsland;  state: orb.state }
                            RibbitOrb { size: Theme.orbCapsule; state: orb.state }
                            RibbitOrb { size: Theme.orbPanel;   state: orb.state }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: "Estado: " + orb.state
                        font { family: Theme.fontMono; pixelSize: Theme.monoSize }
                        color: Theme.textSecondary
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        rowSpacing: 8; columnSpacing: 8

                        Repeater {
                            model: [
                                { id: "quieto",      label: "Quieto",      tint: Theme.accentPurple },
                                { id: "escuchando",  label: "Escuchando",  tint: Theme.accentCyan },
                                { id: "pensando",    label: "Pensando",    tint: Theme.accentPurple },
                                { id: "feliz",       label: "Feliz",       tint: Theme.success },
                                { id: "enojado",     label: "Enojado",     tint: Theme.error },
                                { id: "confundido",  label: "Confundido",  tint: Theme.warning },
                                { id: "enamorado",   label: "Enamorado",   tint: Theme.error },
                                { id: "baila",       label: "Baila",       tint: Theme.accentCyan },
                                { id: "orgulloso",   label: "Orgulloso",   tint: Theme.success },
                                { id: "puchero",     label: "Puchero",     tint: Theme.warning },
                                { id: "minimalista", label: "Minimalista", tint: Theme.accentCyan }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: orb.state === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: Theme.radiusMd
                                color: active ? Qt.alpha(modelData.tint, 0.28) : Theme.glassElevated
                                border.width: 1
                                border.color: active ? modelData.tint : Theme.borderSpecular
                                scale: tap.pressed ? 0.96 : 1.0
                                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                                Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    text: modelData.label
                                    font { family: Theme.fontUi; pixelSize: Theme.bodySize; weight: Font.Medium }
                                    color: Theme.textPrimary
                                }
                                MouseArea { id: tap; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: orb.state = modelData.id }
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "osd"
        function brightness(): void { OsdState.showBrightness() }
        function volume(): void { OsdState.show("volume", SystemStatus.volume, SystemStatus.muted) }
        function caps(): void { statusChip.check() }
        function chip(text: string, icon: string, on: bool): void { statusChip.show(text, "", icon, on) }
        function slow(): void { SystemStatus.readSlow() }
        function locate(x: int, y: int): void { if (!SystemStatus.gameMode && !SystemStatus.covered) cursorLocator.locate(x, y) }      // en un juego, Ctrl dos veces es agacharse
    }
    IpcHandler {
        target: "toast"
        function send(summary: string, body: string): void { Notifs.toast(summary, body, "") }
    }
    // Alt + Tab: abre el selector o pasa a la siguiente ventana
    IpcHandler {
        target: "switcher"
        function next(): void { switcherOff.stop(); switcherL.active = true; switcherL.item.next(1) }
        function prev(): void { switcherOff.stop(); switcherL.active = true; switcherL.item.next(-1) }
        function release(): void { switcherOff.stop(); switcherL.active = true; switcherL.item.altReleased() }
    }
    // Impr Pant: captura inteligente
    IpcHandler {
        target: "capture"
        function start(): void { Overlays.capture() }
    }
    IpcHandler {
        target: "setup"
        function start(step: int): void { Overlays.open("setup"); if (setupL.item) setupL.item.step = step }
    }
    IpcHandler {
        target: "app"
        function personalizar(page: string): void { Overlays.app("personalizar", page) }
        function store(): void { Overlays.app("store") }
        function search(text: string): void { Overlays.app("store", text) }     // la Tienda con algo ya buscado
        function clips(path: string): void { Overlays.app("clips", path) }
        // un .flatpakref abierto desde Archivos (anura-integrar)
        function flatpakref(path: string, name: string): void {
            StoreTask.start("ref:" + path, "La instalación", name, ["flatpak", "install", "--user", "-y", "--from", path], { started: "Instalando…" })
        }
    }
    IpcHandler {
        target: "anr"
        function warn(name: string, pid: int): void { anrOff.stop(); anrL.active = true; anrL.item.show(name, pid) }
        function clear(pid: int): void { if (anrL.item) anrL.item.clear(pid) }
    }
    IpcHandler {
        target: "dashboard"
        function tab(n: int): void { Overlays.dashTab = n; Overlays.open("dashboard") }
    }
    IpcHandler {
        target: "gamemode"
        function toggle(): void {
            SystemStatus.setGameMode(!SystemStatus.gameMode)
            Notifs.toast(SystemStatus.gameMode ? "Modo Juego activado" : "Modo Juego desactivado",
                         SystemStatus.gameMode ? "Efectos y notificaciones desactivados, mouse sin aceleración y memoria de Ribbit liberada" : "Se restauró la configuración habitual",
                         "input-gaming-symbolic")
        }
    }
    IpcHandler {
        // Pomodoro (el mismo del widget y de la isla): empezar o pausar, y volver a empezar la sesión
        target: "pomodoro"
        function toggle(): void { Focus.toggle() }
        function reset(): void { Focus.reset() }
    }
    IpcHandler {
        // vista rápida de un archivo
        target: "quicklook"
        function file(path: string): void { Overlays.quickLook(path) }
    }
    IpcHandler {
        // compartir un archivo por QR en la red local (clic derecho en Archivos, aviso de captura)
        target: "boveda"
        function open(): void { Overlays.open("boveda") }
        // la cierra sin preguntar (al bloquear o cerrar sesión)
        function lock(): void { Quickshell.execDetached(["anura-boveda", "cerrar", "--forzar"]) }
    }
    IpcHandler {
        target: "share"
        function file(path: string): void { Overlays.share(path) }
    }
    IpcHandler {
        target: "celular"
        function open(): void { Overlays.open("companion") }
        function close(): void { Companion.stop(); if (Overlays.active === "companion") Overlays.close() }
    }
    IpcHandler {
        // clic derecho en Archivos: varias rutas, una por línea
        target: "convert"
        function files(paths: string): void { Overlays.convert(paths.split("\n").filter(p => p)) }
        function clean(paths: string): void { Convert.start(["rastros"], paths.split("\n").filter(p => p)) }
    }
    IpcHandler {
        // repetición instantánea: Alt+F10 guarda los últimos 30 s
        target: "replay"
        function save(): void { SystemStatus.saveReplay() }
        function toggle(): void { Prefs.set("replay", !Prefs.replay) }
    }
    IpcHandler {
        target: "dnd"
        function toggle(): void { Notifs.doNotDisturb = !Notifs.doNotDisturb }
    }
}
