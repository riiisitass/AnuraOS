import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../theme"
import "../../components"
import "../../services"

// Barra superior de AnuraOS: tres islas flotantes en Tonal Translúcido.
//   Izquierda: marca AnuraOS (abre el lanzador)
//   Centro:    Isla Dinámica (reloj ↔ Ribbit AI con rebote elástico)
//   Derecha:   estado del sistema (red, Bluetooth, volumen, batería, avisos, apagado)
//
// La ventana es transparente y solo las islas reciben clics (mask). El blur lo
// pone Hyprland por el namespace "anura-bar" (hypr/glass.lua).
PanelWindow {
    id: bar

    // ── API pública ─────────────────────────────────────────
    // Ribbit pensando o recién terminado → la isla se expande
    property bool ribbitActive: Ribbit.busy || (Ribbit.happy && !Ribbit.panelOpen)
    property string ribbitText: Ribbit.busy ? Ribbit.busyLabel : "Ribbit · Respuesta lista"
    signal launcherRequested()
    signal popoverRequested(string name)   // "network" | "bluetooth" | "audio" | "battery" | "notifications" | "power" | "calendar"

    // ── Capa ────────────────────────────────────────────────
    WlrLayershell.namespace: "anura-bar"
    WlrLayershell.layer: WlrLayer.Top
    anchors { top: true; left: true; right: true }
    color: "transparent"
    // Espacio extra bajo las islas para la sombra; no se reserva.
    implicitHeight: Theme.barMargin + Theme.barHeight + Theme.space6
    // con una ventana maximizada la barra se esconde arriba (la ventana usa toda la pantalla);
    // vuelve al llevar el puntero al borde superior
    readonly property bool maxed: (Hyprland.focusedWorkspace?.hasFullscreen ?? false) || Desk.zen
    property bool peek: false
    readonly property bool tucked: maxed && !peek && !appMenu.visible
    property real barY: tucked ? -(Theme.barHeight + Theme.space4) : Theme.barMargin
    Behavior on barY { NumberAnimation { duration: Motion.ambient; easing.type: Motion.fastEasing } }
    // Fusión Anura: tras el bloqueo las islas bajan justo detrás de la onda (sin Behavior: la sigue cuadro a cuadro)
    readonly property real fusionOff: (1 - Fusion.chrome) * (Theme.barMargin + Theme.barHeight + Theme.space4)
    Timer { id: unpeek; interval: 700; onTriggered: bar.peek = false }
    HoverHandler { onHoveredChanged: if (hovered) unpeek.stop(); else { peekDelay.stop(); unpeek.restart() } }
    onMaxedChanged: if (!maxed) { peek = false; peekDelay.stop() }
    // Escondida, solo la franja de arriba despierta la barra. Deja libre la esquina de los botones de la ventana
    // maximizada (cerrar, minimizar…) y pide una pausa breve: ir hacia la «×» ya no baja la barra encima de ellos.
    readonly property int buttonsCorner: 240
    readonly property bool buttonsRight: Prefs.windowButtons === "derecha"
    Item {
        id: topEdge
        x: bar.buttonsRight ? 0 : bar.buttonsCorner
        width: parent.width - bar.buttonsCorner; height: 3
        HoverHandler { onHoveredChanged: if (hovered) { unpeek.stop(); peekDelay.restart() } else peekDelay.stop() }
    }
    Timer { id: peekDelay; interval: 280; onTriggered: bar.peek = true }
    exclusiveZone: maxed ? 0 : Theme.barMargin + Theme.barHeight
    // esquina activa: el puntero en la esquina superior izquierda abre el lanzador
    Item {
        id: corner
        width: 6; height: 6
        // una vez por llegada: abre (no alterna) y no se vuelve a armar hasta 1 s después
        property double last: 0
        HoverHandler { id: ch; enabled: Prefs.hotCorner; onHoveredChanged: if (hovered) cornerWait.restart(); else cornerWait.stop() }
        Timer { id: cornerWait; interval: 120; onTriggered: if (Date.now() - corner.last > 1000) { corner.last = Date.now(); Overlays.open("launcher") } }
    }
    mask: Region {
        Region { item: bar.tucked ? topEdge : null }
        // con los botones de la ventana a la izquierda, la esquina activa no les quita el clic
        Region { item: bar.tucked && !bar.buttonsRight ? null : corner }
        Region { item: leftIsland }
        Region { item: centerIsland }
        Region { item: rightIsland }
    }

    // ═════════════════ Isla izquierda ═════════════════
    GlassPanel {
        tint: Prefs.blurIslands ? Theme.glassSmoke : Theme.glassBase; borderColor: Prefs.blurIslands ? Theme.smokeBorder : Theme.borderSpecular
        id: leftIsland
        elevated: true
        radius: Theme.radiusFull
        x: Theme.barMargin
        y: bar.barY - bar.fusionOff
        height: Theme.barHeight
        // simétrica: 12 px de vidrio antes del logo y después del último elemento (texto o puntos)
        width: brand.x + brand.implicitWidth
            + (wsRow.visible ? Theme.space2 + wsRow.implicitWidth : 0)
            + (appRow.visible ? (wsRow.visible ? Theme.space2 : 0) + appRow.implicitWidth
                              : (wsRow.visible ? Theme.space3 : Theme.space1))
        // transición elástica del ancho (se pasa apenas y se acomoda)
        Behavior on width { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: 0.45; epsilon: 0.5 } }
        clip: true

        // Frame 21: la app enfocada a continuación de la marca
        readonly property var active: ToplevelManager.activeToplevel
        readonly property bool own: active?.appId === "org.quickshell"      // ventana del propio escritorio
        // con ID tipo io.calamares.calamares la búsqueda directa falla: se prueba con su último tramo
        // depende también de la lista de lanzadores: al arrancar aún no está cargada y la primera ventana
        // quedaba con su título y el ícono genérico hasta cambiar de ventana
        readonly property var activeEntry: {
            if (!active || DesktopEntries.applications.values.length === 0) return null
            return DesktopEntries.heuristicLookup(active.appId)
                ?? DesktopEntries.heuristicLookup((active.appId || "").split(".").pop())
        }
        // ventanas del propio shell (Personalizar, Tienda…): su título, no «Quickshell»
        readonly property string activeName: !active ? "" : (active.appId === "org.quickshell" || active.appId.startsWith("anura-") ? (active.title || "AnuraOS") : (activeEntry ? AppProc.title(activeEntry, active.appId) : (active.title || active.appId || "")))   // sin lanzador: el título, nunca el ID crudo

        // su ícono propio: sin esto salía el genérico verde de Quickshell
        readonly property string activeIcon: active?.appId === "org.quickshell"
            ? (active.title === "Anura Store" ? "anura-tienda" : active.title === "Clips" ? "anura-clips" : "anura-personalizar")
            : (activeEntry?.icon ?? "application-x-executable")

        IslandButton {
            id: brand
            label: "Abrir el menú Inicio"
            // el resalte queda a 4 px del borde de la isla por los cuatro lados (concéntrico): antes
            // quedaba a 8 a la izquierda y a 4 a la derecha, y sin app abierta se veía cortado
            x: Theme.space1
            anchors.verticalCenter: parent.verticalCenter
            padding: Theme.space2
            onClicked: bar.launcherRequested()

            Row {
                spacing: Theme.space2

                // símbolo de AnuraOS a 16 px, con la tinta del tema y sin sombra (el vidrio da el contraste)
                AnuraLogo {
                    id: brandLogo
                    anchors.verticalCenter: parent.verticalCenter
                    size: 16
                    // micro-respuesta: se inclina y crece un poco al pasar el mouse; pulso al abrir el lanzador
                    property real hov: brand.hovered ? 1.12 : 1
                    property real pop: 1
                    scale: hov * pop
                    rotation: brand.hovered ? -8 : 0
                    Behavior on hov { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.005 } }
                    Behavior on rotation { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.1 } }
                    SequentialAnimation {
                        id: brandPop
                        NumberAnimation { target: brandLogo; property: "pop"; to: 1.22; duration: Motion.press; easing.type: Easing.OutQuad }
                        NumberAnimation { target: brandLogo; property: "pop"; to: 1; duration: Motion.ambient; easing.type: Easing.OutBack }
                    }
                    Connections {
                        target: Overlays
                        function onActiveChanged() { if (Overlays.active === "launcher") brandPop.restart() }
                    }
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AnuraOS"
                    width: implicitWidth
                    font.pixelSize: Theme.bodySize + 2
                    font.weight: Font.DemiBold
                }
            }
        }

        // escritorios: solo aparecen cuando usas más de uno; clic para ir, rueda para pasar
        Row {
            id: wsRow
            readonly property int activeWs: Hyprland.focusedWorkspace?.id ?? 1
            readonly property var used: Hyprland.workspaces.values.filter(w => w.id > 0).map(w => w.id)
            readonly property int count: Math.max(activeWs, ...used, 1)
            visible: count > 1
            x: brand.x + brand.width + Theme.space2
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.space1
            Repeater {
                model: wsRow.count
                Rectangle {
                    required property int index
                    readonly property bool cur: index + 1 === wsRow.activeWs
                    readonly property bool busy: wsRow.used.indexOf(index + 1) >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: cur ? 22 : 8; height: 8; radius: 4
                    color: cur ? Theme.accentPurple : busy ? Theme.textSecondary : Qt.alpha(Theme.textSecondary, 0.35)
                    Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + (index + 1) + " })") }
                }
            }
            StepWheel {
                onStep: dir => Hyprland.dispatch("hl.dsp.focus({ workspace = '" + (dir < 0 ? "r+1" : "r-1") + "' })")
            }
        }

        // clic en el nombre de la app: menú de la ventana (como el menú de la barra de título)
        MouseArea {
            anchors.fill: appRow
            visible: appRow.visible
            cursorShape: Qt.PointingHandCursor
            onClicked: { if (!appMenu.visible) pinRead.running = true; appMenu.visible = !appMenu.visible }
            // «Siempre visible» dice si ya lo está, para que el mismo renglón la suelte. Se pregunta a
            // Hyprland al abrir: lo que guarda Quickshell de la ventana no se actualiza al fijarla
            Process {
                id: pinRead
                property bool pinned: false
                command: ["hyprctl", "activewindow", "-j"]
                stdout: StdioCollector { onStreamFinished: { try { pinRead.pinned = !!JSON.parse(text).pinned } catch (e) { pinRead.pinned = false } } }
            }
        }
        PopupWindow {
            id: appMenu
            anchor.window: bar
            anchor.rect.x: leftIsland.x + appRow.x
            anchor.rect.y: Theme.barMargin + Theme.barHeight + Theme.space2
            grabFocus: true
            implicitWidth: 230
            implicitHeight: menuCol.implicitHeight + Theme.space2 * 2
            color: "transparent"
            function run(lua) { visible = false; Hyprland.dispatch(lua) }
            GlassPanel {
                focus: true; Keys.onEscapePressed: appMenu.visible = false
                anchors.fill: parent
                elevated: true
                tint: Prefs.solid ? Theme.menuSmoke : Theme.menuGlass
                borderColor: Theme.menuBorder
                radius: Theme.radiusPanel
                Column {
                    id: menuCol
                    x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space2 * 2
                    Repeater {
                        model: [
                            { t: "Minimizar", i: "window-minimize-symbolic", a: () => appMenu.run("hl.dsp.window.move({ workspace = 'special:minimizadas', follow = false })") },
                            { t: "Maximizar o restaurar", i: "window-maximize-symbolic", a: () => appMenu.run("hl.dsp.window.fullscreen({ mode = 'maximized' })") },
                            { t: "A la izquierda", i: "go-previous-symbolic", a: () => { appMenu.visible = false; Quickshell.execDetached(["anura-ventana", "izquierda"]) } },
                            { t: "A la derecha", i: "go-next-symbolic", a: () => { appMenu.visible = false; Quickshell.execDetached(["anura-ventana", "derecha"]) } },
                            { t: "Centrar", i: "zoom-fit-best-symbolic", a: () => { appMenu.visible = false; Quickshell.execDetached(["anura-ventana", "centrar"]) } },
                            // pin solo vale en ventanas flotantes y, a ciegas, a veces la dejaba fija sin poder soltarla:
                            // se decide según su estado real, igual que Super + P
                            { t: pinRead.pinned ? "Quitar siempre visible" : "Siempre visible", i: "view-pin-symbolic",
                              a: () => { appMenu.visible = false; Quickshell.execDetached(["hyprctl", "eval", "anura_pin()"]) } },
                            { t: "Nueva ventana", i: "window-new-symbolic", show: !!leftIsland.activeEntry && !leftIsland.own, a: () => { appMenu.visible = false; AppProc.launch(leftIsland.activeEntry) } },
                            { t: "Al siguiente escritorio", i: "go-next-symbolic", a: () => appMenu.run("hl.dsp.window.move({ workspace = 'r+1' })") },
                            { t: "Captura de la ventana", i: "camera-photo-symbolic", a: () => { appMenu.visible = false; Quickshell.execDetached(["sh", "-c", "sleep 0.3; exec anura-screenshot ventana"]) } },
                            { t: "Cerrar", i: "window-close-symbolic", a: () => appMenu.run("hl.dsp.window.close()") },
                            // cierra la app entera (todas sus ventanas y lo que deja en segundo plano), no solo esta ventana.
                            // Personalizar y la Tienda son parte del escritorio: ahí solo la ventana (antes lo cerraba entero)
                            { t: "Salir de la app", i: "application-exit-symbolic", show: !leftIsland.own, a: () => { appMenu.visible = false
                                AppProc.quit({ entry: leftIsland.activeEntry }, [leftIsland.active?.appId ?? ""]) } },
                            { t: "Forzar cierre", i: "process-stop-symbolic", danger: true, show: !leftIsland.own, a: () => { appMenu.visible = false; Quickshell.execDetached(["anura-matar-juego"]) } }
                        ].filter(m => m.show !== false)
                        Rectangle {
                            required property var modelData
                            width: menuCol.width; height: 36; radius: Theme.radiusMd
                            color: ma.containsMouse ? Theme.hoverTint : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Row {
                                anchors.verticalCenter: parent.verticalCenter; x: Theme.space3; spacing: Theme.space3
                                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.danger ? Theme.error : Theme.textPrimary }
                                Txt { anchors.verticalCenter: parent.verticalCenter; width: 170; text: modelData.t; elide: Text.ElideRight; color: modelData.danger ? Theme.error : Theme.textPrimary }
                            }
                            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.a() }
                        }
                    }
                }
            }
        }

        Row {
            id: appRow
            visible: Prefs.showActiveApp && leftIsland.active !== null && leftIsland.activeName !== ""
            anchors.left: wsRow.visible ? wsRow.right : brand.right
            anchors.leftMargin: wsRow.visible ? Theme.space2 : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.space2
            rightPadding: Theme.space3
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Theme.separator }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                themeName: leftIsland.activeIcon
                size: 18
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 220)
                text: leftIsland.activeName
                font.weight: Font.Medium
            }
        }
    }

    // ═════════════════ Isla central · Isla Dinámica ═════════════════
    GlassPanel {
        tint: Prefs.blurIslands ? Theme.glassSmoke : Theme.glassBase; borderColor: Prefs.blurIslands ? Theme.smokeBorder : Theme.borderSpecular
        id: centerIsland
        // con el widget de reloj en el escritorio se puede ocultar (salvo con Ribbit activo)
        // (al quitar el widget de reloj vuelve sola, y con música sonando aparece igual)
        visible: !(Desk.hideIslandClock && Desk.has("clock")) || bar.ribbitActive || (Media.playing && Media.isSong)
        elevated: true
        radius: Theme.radiusFull
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.barY - bar.fusionOff
        height: Theme.barHeight

        // Frame 19A: con música sonando la isla muestra carátula, título y ecualizador
        // isla dinámica: al cambiar volumen o brillo, la isla se abre con el nivel (en vez de la píldora lateral)
        readonly property bool osd: OsdState.showing && !bar.ribbitActive
        readonly property bool music: Media.playing && Media.isSong && !bar.ribbitActive && !osd
        Component.onCompleted: OsdState.islandAvailable = Qt.binding(() => centerIsland.visible)
        readonly property real targetWidth: bar.ribbitActive ? ribbitRow.implicitWidth + Theme.space6 * 2
                                          : osd ? 260
                                          : music ? musicRow.implicitWidth + Theme.space2 * 2
                                          : clockRow.implicitWidth + Theme.space6 * 2
        width: targetWidth
        Behavior on width {
            SpringAnimation {
                mass: Motion.springMass
                spring: Motion.qtSpring
                damping: 0.42      // Isla Dinámica: rebote elástico al cambiar de contenido
                epsilon: 0.25
            }
        }

        Item {
            anchors.fill: parent
            clip: true

            // Estado OSD: ícono, barra con el degradado firma y porcentaje
            Row {
                id: osdRow
                anchors.centerIn: parent
                spacing: Theme.space3
                opacity: centerIsland.osd ? 1 : 0
                scale: centerIsland.osd ? 1 : 0.9
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: OsdState.kind !== "volume" ? "" : (OsdState.muted || OsdState.value === 0 ? "volume-off" : OsdState.value < 0.5 ? "volume-low" : "volume")
                    themeName: OsdState.kind === "mic" ? (OsdState.muted ? "microphone-disabled-symbolic" : "audio-input-microphone-symbolic") : OsdState.kind === "brightness" ? "display-brightness-symbolic" : ""
                    size: 18
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: OsdState.kind !== "mic"
                    width: 150; height: 6; radius: 3
                    color: Theme.surfaceHigh
                    Rectangle {
                        width: parent.width * (OsdState.muted ? 0 : OsdState.value); height: parent.height; radius: 3
                        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.accentPurple }
                            GradientStop { position: 1.0; color: Theme.accentPurple }
                        }
                    }
                    // marcas en 25, 50 y 75 %: se lee el nivel sin mirar la cifra
                    Repeater {
                        model: [0.25, 0.5, 0.75]
                        Rectangle {
                            required property real modelData
                            x: parent.width * modelData - 1; width: 2; height: parent.height; radius: 1
                            color: Theme.glassBase; opacity: 0.55
                        }
                    }
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: OsdState.kind === "mic" ? implicitWidth : 40; horizontalAlignment: Text.AlignRight
                    text: OsdState.kind === "mic" ? (OsdState.muted ? "Micrófono silenciado" : "Micrófono activado") : OsdState.muted ? "Mudo" : Math.round(OsdState.value * 100) + "%"
                    font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                }
            }

            // Estado normal: reloj
            Row {
                id: clockRow
                anchors.centerIn: parent
                spacing: Theme.space2
                opacity: bar.ribbitActive || centerIsland.music || centerIsland.osd ? 0 : 1
                scale: bar.ribbitActive || centerIsland.music || centerIsland.osd ? 0.9 : 1
                Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

                // temporizador en marcha: cuánto falta (y cuántos más hay)
                Row {
                    visible: Timers.list.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.space1 + 2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "alarm-symbolic"; size: 15; tinted: true; color: Theme.accentPurple }
                    Txt { anchors.verticalCenter: parent.verticalCenter; visible: text !== ""; width: Math.min(implicitWidth, 110); text: Timers.next?.label ?? ""; color: Theme.textSecondary; elide: Text.ElideRight }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Timers.text + (Timers.list.length > 1 ? " +" + (Timers.list.length - 1) : ""); font.weight: Font.DemiBold }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "·"; color: Theme.textSecondary }
                }
                // Pomodoro en marcha: aro de progreso morado-cian y minutos restantes junto a la hora
                Row {
                    visible: Focus.running
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.space1 + 2
                    Canvas {
                        id: focusRing
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16
                        readonly property real p: Focus.progress
                        readonly property bool brk: Focus.onBreak
                        onPChanged: requestPaint()
                        onBrkChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset(); c.lineWidth = 2.5; c.lineCap = "round"
                            c.strokeStyle = Theme.hoverTint; c.beginPath(); c.arc(8, 8, 6, 0, Math.PI * 2); c.stroke()
                            const g = c.createLinearGradient(0, 0, 16, 16)
                            g.addColorStop(0, brk ? Theme.success : Theme.accentPurple); g.addColorStop(1, Theme.accentPurple)
                            c.strokeStyle = g; c.beginPath(); c.arc(8, 8, 6, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.02, p)); c.stroke()
                        }
                    }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: implicitWidth; text: Focus.text
                        font.pixelSize: Theme.bodySize; font.weight: Font.Medium; font.features: { "tnum": 1 }
                        color: Focus.onBreak ? Theme.success : Theme.textSecondary
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "·"; color: Theme.textSecondary }
                }
                Txt {
                    text: Clock.time
                    width: implicitWidth
                    font.pixelSize: Theme.bodySize + 2
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Txt {
                    text: "·"
                    width: implicitWidth
                    color: Theme.textSecondary
                }
                Txt {
                    text: Clock.date
                    width: implicitWidth
                    font.pixelSize: Theme.bodySize + 1
                    color: Theme.textSecondary
                }
            }

            // Estado música (Frame 19A)
            Row {
                id: musicRow
                anchors.verticalCenter: parent.verticalCenter
                x: Theme.space2
                spacing: Theme.space3
                opacity: centerIsland.music ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                RoundCover { anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: Theme.radiusXs; iconSize: 14 }
                Column {
                    id: songInfo
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    readonly property real w: Math.max(120, Math.min(220, Math.max(songT.implicitWidth, songA.implicitWidth)))
                    Txt { id: songT; width: songInfo.w; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Txt { id: songA; width: songInfo.w; text: Media.artist; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
                    // avance de la canción, fino y del color de la carátula (sin duración conocida, no se dibuja)
                    Item {
                        width: songInfo.w; height: 4
                        visible: Media.length > 0
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Theme.separator }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(2, parent.width * Media.progress); height: 2; radius: 1
                            color: Media.artTone
                            Behavior on color { ColorAnimation { duration: Motion.ambient } }
                        }
                    }
                }
                Item { width: Theme.space2; height: 1 }
                // al pasar el mouse, el ecualizador deja su lugar a anterior, pausa y siguiente
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: islandHover.hovered && centerIsland.music ? ctlRow.implicitWidth : eq.implicitWidth
                    height: 28
                    Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                    Row {
                        id: ctlRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        opacity: islandHover.hovered && centerIsland.music ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast } }
                        Repeater {
                            model: ["prev", "toggle", "next"]
                            Rectangle {
                                id: ctl
                                required property string modelData
                                width: 28; height: 28; radius: 14
                                color: ctlHover.hovered ? Qt.alpha(Theme.textPrimary, 0.12) : "transparent"
                                Icon {
                                    anchors.centerIn: parent
                                    themeName: ctl.modelData === "prev" ? "media-skip-backward-symbolic"
                                             : ctl.modelData === "next" ? "media-skip-forward-symbolic"
                                             : Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                                    size: ctl.modelData === "toggle" ? 16 : 14
                                    tinted: true; color: Theme.textPrimary
                                }
                                HoverHandler { id: ctlHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ctl.modelData === "prev" ? Media.previous() : ctl.modelData === "next" ? Media.next() : Media.toggle()
                                }
                            }
                        }
                    }
                Row {
                    id: eq
                    opacity: islandHover.hovered && centerIsland.music ? 0 : 1
                    visible: opacity > 0
                    Behavior on opacity { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast } }
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    // 20 cuadros por segundo: a los Hz de la pantalla, la barra y su blur se dibujaban sin parar con la música.
                    // Jugando, con algo a pantalla completa o sin gráfica 3D: barras quietas
                    property real beat: 0
                    readonly property bool on: centerIsland.music && !SystemStatus.gameMode && !SystemStatus.covered && !Fusion.lowPower
                    Timer { interval: 50; repeat: true; running: eq.on; onTriggered: eq.beat += interval / 1000 }
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            anchors.bottom: parent.bottom
                            width: 3; radius: 1.5
                            color: Media.artTone
                            Behavior on color { ColorAnimation { duration: Motion.ambient } }
                            // cada barra sube y baja a su propio ritmo, de 5 px a su altura máxima
                            readonly property real period: 2 * (Motion.release + index * 70) / 1000
                            height: eq.on ? 5 + (11 - index * 2) * (0.5 - 0.5 * Math.cos(2 * Math.PI * eq.beat / period)) : 6
                        }
                    }
                }
                }
                // la hora sigue a la vista dentro de la isla (antes colgaba en una ficha bajo la barra,
                // tapada por las ventanas)
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Theme.separator }
                Row {
                    visible: Timers.list.length > 0
                    anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "alarm-symbolic"; size: 14; tinted: true; color: Theme.accentPurple }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Timers.text; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize - 1 }
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: implicitWidth; rightPadding: Theme.space3
                    verticalAlignment: Text.AlignVCenter
                    text: Clock.time; color: Theme.textSecondary
                    font.pixelSize: Theme.bodySize - 1; font.weight: Font.Medium; font.features: { "tnum": 1 }
                }
            }

            // Estado Ribbit AI
            Row {
                id: ribbitRow
                anchors.centerIn: parent
                spacing: Theme.space3
                opacity: bar.ribbitActive ? 1 : 0
                scale: bar.ribbitActive ? 1 : 0.9
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
                Behavior on scale { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

                RibbitOrb {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Theme.orbIsland
                    glow: false; reactive: false
                    state: Ribbit.busy ? Ribbit.glance : "feliz"; talking: Ribbit.talking
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: bar.ribbitText
                    width: Math.min(implicitWidth, 320)
                    font.weight: Font.Medium
                }
                // Onda: 5 barras que suben y bajan desfasadas
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Repeater {
                        model: 5
                        Rectangle {
                            id: wbar
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 16
                            radius: 1.5
                            color: Theme.accentPurple
                            transformOrigin: Item.Center
                            scale: 0.35
                            SequentialAnimation on scale {
                                running: Ribbit.busy && !SystemStatus.gameMode && !SystemStatus.covered
                                loops: Animation.Infinite
                                PauseAnimation { duration: wbar.index * 90 }
                                NumberAnimation { to: 1.0;  duration: Motion.ambient; easing.type: Motion.ambientEasing }
                                NumberAnimation { to: 0.35; duration: Motion.ambient; easing.type: Motion.ambientEasing }
                                PauseAnimation { duration: (4 - wbar.index) * 90 }
                            }
                        }
                    }
                }
            }
        }

        // Clic: abre (o cierra) la cápsula de Ribbit AI
        // Clic izquierdo: menú de la isla (fecha y calendario). Clic derecho: Ribbit AI.
        TapHandler { acceptedButtons: Qt.LeftButton; onTapped: centerIsland.music ? Overlays.toggle("music") : bar.popoverRequested("calendar") }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: Overlays.toggle(Ribbit.busy ? "ribbit-panel" : "ribbit-capsule") }
        HoverHandler { id: islandHover; cursorShape: Qt.PointingHandCursor }
    }

    // ═════════════════ Isla derecha ═════════════════
    GlassPanel {
        tint: Prefs.blurIslands ? Theme.glassSmoke : Theme.glassBase; borderColor: Prefs.blurIslands ? Theme.smokeBorder : Theme.borderSpecular
        id: rightIsland
        elevated: true
        radius: Theme.radiusFull
        anchors.right: parent.right
        anchors.rightMargin: Theme.barMargin
        y: bar.barY - bar.fusionOff
        height: Theme.barHeight
        width: status.implicitWidth + Theme.space1 * 2

        Row {
            id: status
            x: Theme.space1
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // Privacidad: un punto por lo que se está usando (micrófono naranja, cámara verde,
            // pantalla compartida azul); al pasar el puntero se despliega quién lo usa
            Rectangle {
                id: privPill
                readonly property bool on: Privacy.any
                readonly property bool expanded: on && privHover.hovered
                visible: width > 0.5
                anchors.verticalCenter: parent.verticalCenter
                height: 30; radius: 15
                width: on ? (expanded ? privTxt.implicitWidth + privDots.width + Theme.space3 * 3 : privDots.width + Theme.space3 * 2) : 0
                Behavior on width { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
                color: Qt.alpha(Privacy.mic ? Theme.warning : Privacy.camera ? Theme.success : Theme.accentPurple, expanded ? 0.22 : 0.14)
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                clip: true
                Row {
                    id: privDots
                    x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Repeater {
                        model: [{ on: Privacy.mic, c: Theme.warning }, { on: Privacy.camera, c: Theme.success }, { on: Privacy.screen, c: Theme.accents[0] }]
                        Rectangle {
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            visible: modelData.on
                            width: 8; height: 8; radius: 4; color: modelData.c
                            // entra creciendo desde el centro
                            scale: modelData.on ? 1 : 0
                            Behavior on scale { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: Motion.qtEpsilon } }
                        }
                    }
                }
                Txt {
                    id: privTxt
                    anchors { left: privDots.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    width: implicitWidth
                    opacity: privPill.expanded ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    text: Privacy.summary
                    font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                }
                HoverHandler { id: privHover }
            }
            Item { visible: privPill.visible; width: Theme.space1; height: 1 }

            // Celular conectado por QR: recuerda que hay una página abierta; clic abre la tarjeta para desconectarlo
            Rectangle {
                visible: Companion.connected
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? phRow.implicitWidth + Theme.space4 * 2 : 0
                height: 30; radius: 15
                color: phHover.hovered ? Theme.tonalContainerHover : Theme.tonalContainer
                Row {
                    id: phRow
                    anchors.centerIn: parent; spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "phone-symbolic"; size: 13; color: Theme.inkOnTonal; tinted: true }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Companion.device; color: Theme.inkOnTonal; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
                }
                HoverHandler { id: phHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Overlays.toggle("companion") }
            }
            Item { visible: Companion.connected; width: Theme.space1; height: 1 }

            // Grabando: píldora roja con el tiempo; clic la detiene
            Rectangle {
                id: recPill
                visible: SystemStatus.recording
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? recRow.implicitWidth + Theme.space4 * 2 : 0
                height: 30; radius: 15
                color: Qt.alpha(Theme.error, recHover.hovered ? 0.3 : 0.18)
                border.width: 1; border.color: Qt.alpha(Theme.error, 0.55)
                property int secs: 0
                Timer { interval: 1000; repeat: true; running: SystemStatus.recording; triggeredOnStart: true
                        onTriggered: recPill.secs = Math.round((Date.now() - SystemStatus.recStart) / 1000) }
                Row {
                    id: recRow
                    anchors.centerIn: parent
                    spacing: Theme.space2
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4; color: Theme.error
                        SequentialAnimation on opacity {
                            running: SystemStatus.recording && !SystemStatus.gameMode && !SystemStatus.covered; loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: Motion.pulse } NumberAnimation { to: 1; duration: Motion.pulse }
                        }
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth
                          text: recHover.hovered ? "Detener" : Math.floor(recPill.secs / 60) + ":" + String(recPill.secs % 60).padStart(2, "0")
                          font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
                }
                HoverHandler { id: recHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: SystemStatus.toggleRecord() }
                KeyArea { name: "Detener grabación de pantalla"; radius: 15; onActivated: SystemStatus.toggleRecord() }
            }
            Item { visible: recPill.visible; width: Theme.space1; height: 1 }

            // Frame 23: con No molestar activo, una píldora al inicio de la isla
            Rectangle {
                visible: Notifs.doNotDisturb
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? dndRow.implicitWidth + Theme.space4 * 2 : 0
                height: 30; radius: 15
                color: Qt.alpha(Theme.error, 0.18)
                border.width: 1; border.color: Qt.alpha(Theme.error, 0.45)
                Row {
                    id: dndRow
                    anchors.centerIn: parent; spacing: Theme.space2
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "weather-clear-night-symbolic"; size: 12; color: Theme.textPrimary }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Notifs.dndUntil > 0 ? "No molestar · hasta " + Clock.theHour(new Date(Notifs.dndUntil)) : "No molestar"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.doNotDisturb = false }
                KeyArea { name: "Desactivar No molestar"; radius: 15; onActivated: Notifs.doNotDisturb = false }
            }
            Item { visible: Notifs.doNotDisturb; width: Theme.space2; height: 1 }

            // aros de rendimiento: uso de CPU y temperatura; al tocarlos se abre el panel con el detalle
            Item {
                visible: Prefs.barPerf
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? perfRow.width + Theme.space2 * 2 : 0; height: 30
                Rectangle { anchors.fill: parent; radius: 15; color: perfHover.hovered ? Theme.hoverTint : "transparent" }
                Row {
                    id: perfRow
                    anchors.centerIn: parent; spacing: Theme.space2
                    RingMeter {
                        value: SystemStatus.cpu
                        label: Math.round(SystemStatus.cpu * 100)
                        tint: SystemStatus.cpu > 0.85 ? Theme.error : SystemStatus.cpu > 0.6 ? Theme.warning : Theme.success
                    }
                    RingMeter {
                        visible: SystemStatus.cpuTemp > 0
                        value: SystemStatus.cpuTemp / 100
                        label: SystemStatus.cpuTemp
                        tint: SystemStatus.cpuTemp > 85 ? Theme.error : SystemStatus.cpuTemp > 70 ? Theme.warning : Theme.accentCyan
                    }
                }
                HoverHandler { id: perfHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { Overlays.dashTab = 1; Overlays.toggle("dashboard") } }
                KeyArea { name: "Abrir rendimiento del sistema"; radius: 15; onActivated: { Overlays.dashTab = 1; Overlays.toggle("dashboard") } }
            }
            IslandButton {
                label: "Red e internet"
                onClicked: bar.popoverRequested("network")
                Icon {
                    name: SystemStatus.netKind
                    // sin conexión: naranja, para notarlo de un vistazo
                    color: SystemStatus.online && !SystemStatus.noInternet ? Theme.textPrimary : Theme.warning
                    tinted: !SystemStatus.online || SystemStatus.noInternet
                }
            }
            IslandButton {
                visible: SystemStatus.btAvailable
                label: "Bluetooth"
                onClicked: bar.popoverRequested("bluetooth")
                Icon {
                    name: SystemStatus.btEnabled ? "bluetooth" : "bluetooth-off"
                    color: SystemStatus.btConnected > 0 ? Theme.accentCyan
                         : SystemStatus.btEnabled ? Theme.textPrimary : Theme.textSecondary
                    tinted: SystemStatus.btConnected > 0
                }
            }
            IslandButton {
                label: "Sonido y volumen"
                onClicked: bar.popoverRequested("audio")
                // rueda: sube o baja el volumen de a 5 % (muestra el OSD); clic del medio: silencia
                StepWheel { onStep: dir => SystemStatus.setVolume(Math.max(0, Math.min(1, SystemStatus.volume + dir * 0.05))) }
                TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: SystemStatus.toggleMute() }
                Icon {
                    name: SystemStatus.muted || SystemStatus.volume === 0 ? "volume-off"
                        : SystemStatus.volume < 0.5 ? "volume-low" : "volume"
                    // silenciado: rojo, para notarlo de un vistazo
                    color: SystemStatus.muted ? Theme.error : Theme.textPrimary
                    tinted: SystemStatus.muted
                }
            }
            IslandButton {
                visible: SystemStatus.hasBattery
                label: "Batería"
                onClicked: bar.popoverRequested("battery")
                HoverHandler { id: batHover }
                Row {
                    spacing: Theme.space1 + 2
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        themeName: "battery-level-" + Math.min(100, Math.round(SystemStatus.battery * 10) * 10)
                                   + (SystemStatus.charging ? "-charging" : "") + "-symbolic"
                        // verde cargando, naranja bajo 20 %, rojo bajo 7 % (los mismos umbrales que los avisos)
                        color: SystemStatus.charging ? Theme.success
                             : SystemStatus.battery < 0.07 ? Theme.error
                             : SystemStatus.battery < 0.20 ? Theme.warning : Theme.textPrimary
                        tinted: SystemStatus.charging || SystemStatus.battery < 0.20
                    }
                    Txt {
                        // al pasar el mouse muestra cuánto le queda (o cuánto falta para llenarse)
                        visible: Prefs.batteryPercent || (batHover.hovered && SystemStatus.batteryTime !== "")
                        anchors.verticalCenter: parent.verticalCenter
                        text: batHover.hovered && SystemStatus.batteryTime !== "" ? Math.round(SystemStatus.battery * 100) + "% · " + SystemStatus.batteryTime : Math.round(SystemStatus.battery * 100) + "%"
                        width: implicitWidth
                        font.pixelSize: Theme.bodySize - 1
                        font.weight: Font.Medium
                        font.features: { "tnum": 1 }
                    }
                }
            }

            Rectangle {     // separador
                width: 1; height: 20
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {     // se desvanece en las puntas, sin corte seco
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Theme.borderSpecular }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
            Item { width: Theme.space1; height: 1 }

            IslandButton {
                label: "Centro de control y notificaciones"
                onClicked: bar.popoverRequested("notifications")
                Icon { name: "bell" }
                Rectangle {     // cuántas sin leer (antes solo un punto)
                    visible: Notifs.count > 0
                    x: Theme.iconSize - 7; y: -3
                    width: Math.max(14, nc.implicitWidth + 6); height: 14; radius: 7
                    color: Theme.accentPurple
                    Txt {
                        id: nc
                        anchors.centerIn: parent
                        width: implicitWidth
                        text: Notifs.count > 9 ? "9+" : Notifs.count
                        color: "white"
                        font.pixelSize: 9; font.weight: Font.Bold
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            IslandButton {
                label: "Menú de sesión y apagado"
                onClicked: bar.popoverRequested("power")
                Icon { name: "power" }
            }
        }
    }
}
