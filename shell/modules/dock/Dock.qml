import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Dock flotante de RanitaxOS: píldora de Liquid Glass centrada abajo.
// Íconos con elevación elástica al pasar el mouse, pulsación, tooltip de vidrio
// y punto de «app abierta» (ToplevelManager de Quickshell, protocolo wlr-foreign-toplevel).
// Solo la píldora y el tooltip reciben clics (mask). Blur: namespace "ranitax-dock".
PanelWindow {
    id: dock

    signal ribbitRequested()
    signal launcherRequested()

    // id, etiqueta, ícono de WhiteSur, comando y patrón de appId (para el punto de abierta)
    property var fixedApps: [
        { id: "start",    label: "Inicio",        theme: "",                          cmd: [],                match: "" },
        { id: "ribbit",   label: "Ribbit AI",     theme: "",                          cmd: [],                match: "" },
        { id: "browser",  label: "Navegador",     theme: "librewolf",                 cmd: ["librewolf"],     match: "librewolf|firefox|chromium|brave" },
        { id: "files",    label: "Archivos",      theme: "thunar",                    cmd: ["thunar"],        match: "thunar|nautilus|dolphin" },
        { id: "terminal", label: "Terminal",      theme: "kitty",                     cmd: ["kitty"],         match: "kitty" },
        { id: "games",    label: "Juegos",        theme: "steam",                     cmd: ["steam"],         match: "steam" },
        { id: "store",    label: "Ranitax Store", theme: "system-software-install",   cmd: ["ranitax-store"], match: "ranitax-store|ranitax.store" }
    ]

    // En la sesión live (Figma Frame 18) el dock suma «Instalar RanitaxOS»
    readonly property bool live: Quickshell.env("USER") === "liveuser" || Quickshell.env("RANITAX_LIVE") === "1"
    readonly property var liveApps: live ? [{ id: "installer", label: "Instalar RanitaxOS", theme: "folder-download", cmd: ["sh", "-c", "pkexec calamares || sudo -E calamares"], match: "calamares" }] : []

    // Fijas + las que el usuario fijó desde el lanzador (Pins)
    readonly property var apps: fixedApps.concat(liveApps).concat(Pins.ids.map(id => {
        const e = DesktopEntries.applications.values.find(x => x.id === id)
        return e ? { id: id, label: e.name, theme: e.icon || "application-x-executable", entry: e,
                     match: id.replace(/\.desktop$/, "").toLowerCase().replace(/[.]/g, "\\.") } : null
    }).filter(x => x !== null))

    // appIds de las ventanas abiertas, en minúsculas
    readonly property var openIds: ToplevelManager.toplevels.values.map(t => (t.appId || "").toLowerCase())
    function isOpen(app) {
        if (!app.match) return false
        const re = new RegExp(app.match)
        return openIds.some(id => re.test(id))
    }

    function activate(app) {
        if (app.id === "ribbit") { dock.ribbitRequested(); return }
        if (app.id === "start") { dock.launcherRequested(); return }
        if (app.id === "store") { Overlays.app("store"); return }
        if (app.entry) { app.entry.execute(); return }
        console.log("[dock] abrir:", app.label, app.cmd.join(" "))
        // Si el programa no está instalado, solo queda el aviso en el log.
        if (app.id === "installer") { Quickshell.execDetached(app.cmd); return }
        Quickshell.execDetached(["sh", "-c", 'command -v "$1" >/dev/null && exec "$@" || echo "[dock] no instalado: $1" >&2', "dock"].concat(app.cmd))
    }

    // ── Capa ────────────────────────────────────────────────
    WlrLayershell.namespace: "ranitax-dock"
    WlrLayershell.layer: WlrLayer.Top
    anchors.bottom: true
    color: "transparent"
    // Ancho de la píldora + aire para el ícono escalado; alto + espacio para el tooltip
    implicitWidth: pill.width + Theme.space6 * 2
    implicitHeight: Theme.barMargin + Theme.dockHeight + 64
    exclusiveZone: Theme.barMargin + Theme.dockHeight
    mask: Region {
        Region { item: pill }
        Region { item: tip.visible ? tip : null }
    }

    // ── Píldora ─────────────────────────────────────────────
    GlassPanel {
        id: pill
        elevated: true
        radius: Theme.radiusFull
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.barMargin
        height: Theme.dockHeight
        width: row.implicitWidth + Theme.space3 * 2

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Theme.space2

            Repeater {
                model: dock.apps

                Item {
                    id: slot
                    required property var modelData
                    required property int index
                    readonly property bool hovered: hh.hovered
                    readonly property bool open: dock.isOpen(modelData)
                    // Frame 6: separador entre Inicio/Ribbit y las apps
                    readonly property bool sepAfter: index === 1 && dock.apps.length > 2

                    width: Theme.dockTile + (sepAfter ? Theme.space4 + 2 : 0)
                    height: Theme.dockTile

                    Rectangle {
                        visible: slot.sepAfter
                        x: Theme.dockTile + Theme.space2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: Theme.dockTile * 0.7; radius: 1
                        color: Theme.borderSpecular
                    }

                    // Ícono animado: se eleva y crece con resorte
                    Item {
                        id: tile
                        width: Theme.dockTile
                        height: parent.height
                        transformOrigin: Item.Bottom

                        property real lift: slot.hovered ? -Theme.dockHoverLift : 0
                        property real grow: tap.pressed ? 0.94 : slot.hovered ? Theme.dockHoverScale : 1.0
                        y: lift
                        scale: grow
                        Behavior on lift { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }
                        Behavior on grow { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

                        // Inicio: insignia con el gradiente firma (las apps traen su propio fondo en WhiteSur)
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            visible: slot.modelData.id === "start"
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.accentPurple }
                                GradientStop { position: 1.0; color: Theme.accentCyan }
                            }
                        }
                        Image {
                            visible: slot.modelData.id === "start"
                            anchors.centerIn: parent
                            width: Theme.dockGlyph + 2; height: width
                            source: Qt.resolvedUrl("../../assets/rana-blanca.png")
                            sourceSize: Qt.size(width * 2, height * 2)
                            smooth: true
                        }
                        // Ícono de app de WhiteSur, a todo el tamaño de la celda
                        // Ribbit AI: el orbe en modo cristal
                        RibbitOrb {
                            visible: slot.modelData.id === "ribbit"
                            anchors.centerIn: parent
                            // el PNG del orbe trae aire alrededor y «minimalista» escala a 0.88:
                            // se compensa para que pese igual que los íconos vecinos
                            size: Theme.dockTile * 1.25
                            glow: false; reactive: false
                            // piensa mientras responde y se alegra un momento al terminar
                            state: Ribbit.busy ? "pensando" : Ribbit.happy ? "feliz" : "minimalista"
                        }
                        // respuesta sin leer (llegó con el panel cerrado)
                        Rectangle {
                            visible: slot.modelData.id === "ribbit" && Ribbit.unread
                            x: parent.width - width - 2; y: 2
                            width: 10; height: 10; radius: 5
                            color: Theme.accentCyan
                            border.width: 2; border.color: Theme.glassBase
                        }
                        Icon {
                            visible: slot.modelData.id !== "ribbit" && slot.modelData.id !== "start"
                            anchors.centerIn: parent
                            themeName: slot.modelData.theme
                            size: Theme.dockTile
                        }
                    }

                    // Punto de app abierta
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        anchors.topMargin: 3
                        width: slot.open ? 5 : 0
                        height: 5
                        radius: 2.5
                        color: Theme.accentCyan
                        opacity: slot.open ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                    }

                    HoverHandler {
                        id: hh
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered) tip.show(slot)
                                          else if (tip.owner === slot) tip.owner = null
                    }
                    TapHandler {
                        id: tap
                        onTapped: dock.activate(slot.modelData)
                    }
                }
            }
        }
    }

    // ── Tooltip ─────────────────────────────────────────────
    GlassPanel {
        id: tip
        property Item owner: null
        property string text: ""
        function show(s) { owner = s; text = s.modelData.label }

        elevated: true
        shadow: false
        radius: Theme.radiusFull
        height: 28
        width: tipText.implicitWidth + Theme.space3 * 2
        visible: opacity > 0
        opacity: owner ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // Centrado sobre el ícono, por encima de su elevación
        x: owner ? Math.round(owner.mapToItem(dock.contentItem, owner.width / 2, 0).x - width / 2) : x
        y: pill.y - height - Theme.space3 - Theme.dockHoverLift
        Behavior on x { enabled: tip.opacity > 0; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        Txt {
            id: tipText
            anchors.centerIn: parent
            text: tip.text
            width: implicitWidth
            font.pixelSize: Theme.labelSize + 1
            font.weight: Font.Medium
        }
    }
}
