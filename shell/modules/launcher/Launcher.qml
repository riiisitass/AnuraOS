import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Menú Inicio / Lanzador (Figma Frame 8): buscador, píldoras de categoría,
// grilla de 6 columnas con las apps reales y pie con usuario, Ajustes y Apagar.
// Flechas mueven la selección, Enter abre, Tab cambia de categoría,
// «? texto» + Enter pregunta a Ribbit AI, Esc cierra.
OverlayWindow {
    id: win
    name: "launcher"
    scrim: true

    readonly property var categories: [
        { label: "Todas",    match: [] },
        { label: "Juegos",   match: ["Game"] },
        { label: "Internet", match: ["Network", "WebBrowser", "Email", "Chat"] },
        { label: "Sistema",  match: ["System", "Settings", "Utility", "TerminalEmulator", "FileManager"] }
    ]
    property int category: 0

    readonly property var allApps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name, "es"))

    function norm(s) { return (s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "") }

    readonly property string query: search.text.trim()
    readonly property bool askMode: search.text.startsWith("?")
    readonly property var results: {
        if (askMode) return []
        const cat = categories[category].match
        const q = norm(query)
        const scored = []
        for (const e of allApps) {
            if (cat.length && !(e.categories || []).some(c => cat.includes(c))) continue
            if (!q) { scored.push({ e: e, s: 0 }); continue }
            const n = norm(e.name)
            const s = n.startsWith(q) ? 0 : n.includes(q) ? 1
                    : (norm(e.genericName).includes(q) || norm(e.comment).includes(q)
                       || (e.keywords || []).some(k => norm(k).includes(q))) ? 2 : -1
            if (s >= 0) scored.push({ e: e, s: s })
        }
        return scored.sort((a, b) => a.s - b.s).map(x => x.e)
    }

    readonly property string userName: {
        const u = Quickshell.env("USER") || "liveuser"
        return u.charAt(0).toUpperCase() + u.slice(1)
    }

    onOpenChanged: if (open) { search.text = ""; category = 0; grid.currentIndex = 0; grid.positionViewAtBeginning(); search.forceActiveFocus() }
    onResultsChanged: { grid.currentIndex = 0; grid.positionViewAtBeginning() }

    function launch(e) {
        if (!e) return
        e.execute()
        Overlays.close()
    }
    // Desinstala en Kitty: el usuario ve qué paquete se quita y confirma ahí (pacman o flatpak preguntan).
    function uninstall(e) {
        if (!e) return
        Overlays.close()
        Quickshell.execDetached(["kitty", "--class", "ranitax-tarea", "--title", "Desinstalar " + e.name, "sh", "-c", `
id="$1"; f=""
for d in "$HOME/.local/share/applications" "$HOME/.local/share/flatpak/exports/share/applications" /var/lib/flatpak/exports/share/applications /usr/share/applications; do
    [ -f "$d/$id.desktop" ] && { f="$d/$id.desktop"; break; }
done
case "$f" in
    "") echo "No encontré el archivo de la app $id." ;;
    *flatpak*) echo "Se desinstalará $2 (Flatpak: $id)."; flatpak uninstall "$id" ;;
    *) p=$(pacman -Qqo "$f" 2>/dev/null)
       if [ -z "$p" ]; then echo "$2 no viene de un paquete; se borra su acceso."; rm -i "$f"
       else echo "Se desinstalará $2 (paquete $p) y lo que ya no use."; sudo pacman -Rns "$p"; fi ;;
esac
printf '\nEnter para cerrar '; read -r _`, "desinstalar", e.id, e.name])
    }
    function askRibbit() {
        Ribbit.draft = search.text.replace(/^\?\s*/, "")
        Overlays.open("ribbit-capsule")
    }
    function submit() { askMode ? askRibbit() : launch(results[grid.currentIndex]) }
    function openSettings() {
        Overlays.app("personalizar", "resumen")
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: 860
        height: Math.min(660, win.height - win.topZone - win.bottomZone - Theme.space6 * 2)
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        readonly property int pad: Theme.space6

        // ── Buscador ──
        Rectangle {
            id: searchBox
            x: card.pad; y: card.pad
            width: card.width - card.pad * 2
            height: 46
            radius: Theme.radiusMd
            color: Theme.hoverTint
            border.width: 1
            border.color: search.activeFocus ? Qt.alpha(Theme.accentPurple, 0.55) : Theme.borderSpecular
            Icon { id: lupa; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 18; color: Theme.textSecondary }
            TextInput {
                id: search
                anchors { left: lupa.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize + 2
                clip: true
                Txt {
                    anchors.fill: parent
                    visible: search.text === ""
                    text: "Buscar apps y archivos..."
                    color: Theme.textSecondary
                    font.pixelSize: Theme.bodySize + 2
                }
                Keys.onReturnPressed: win.submit()
                Keys.onEnterPressed: win.submit()
                Keys.onDownPressed: grid.moveCurrentIndexDown()
                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onRightPressed: event => { if (cursorPosition === text.length) grid.moveCurrentIndexRight(); else event.accepted = false }
                Keys.onLeftPressed: event => { if (cursorPosition === text.length && grid.currentIndex > 0) grid.moveCurrentIndexLeft(); else event.accepted = false }
                Keys.onTabPressed: win.category = (win.category + 1) % win.categories.length
            }
        }

        // ── Categorías ──
        Row {
            id: pills
            x: card.pad
            anchors.top: searchBox.bottom
            anchors.topMargin: Theme.space4
            spacing: Theme.space2
            Repeater {
                model: win.categories
                Rectangle {
                    id: pill
                    required property var modelData
                    required property int index
                    readonly property bool active: win.category === index
                    width: lbl.implicitWidth + Theme.space4 * 2
                    height: 32
                    radius: 16
                    color: active ? Theme.accentPurple : pillHover.hovered ? Theme.pressTint : Theme.hoverTint
                    border.width: active ? 0 : 1
                    border.color: Theme.borderSpecular
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    Txt {
                        id: lbl
                        anchors.centerIn: parent
                        width: implicitWidth
                        text: pill.modelData.label
                        font.weight: Font.Medium
                        color: pill.active ? "white" : Theme.textPrimary
                    }
                    HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { win.category = pill.index; search.forceActiveFocus() } }
                }
            }
        }

        // ── Grilla ──
        GridView {
            id: grid
            x: card.pad
            anchors.top: pills.bottom
            anchors.topMargin: Theme.space4
            anchors.bottom: footerSep.top
            anchors.bottomMargin: Theme.space3
            width: card.width - card.pad * 2
            cellWidth: Math.floor(width / 6)
            cellHeight: 132
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.results
            highlightFollowsCurrentItem: false

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool sel: GridView.isCurrentItem
                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Theme.space1
                    radius: Theme.radiusMd
                    // Frame 8: la celda activa es vidrio claro con borde especular
                    color: cell.sel ? Theme.pressTint : cellHover.hovered ? Theme.hoverTint : "transparent"
                    border.width: cell.sel || cellHover.hovered ? 1 : 0
                    border.color: Theme.borderSpecular
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
                Icon {
                    id: appIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 24
                    themeName: cell.modelData.icon || "application-x-executable"
                    size: 52
                    property real s: cellTap.pressed ? 0.92 : cellHover.hovered ? 1.06 : 1
                    scale: s
                    Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: appIcon.bottom
                    anchors.topMargin: Theme.space3
                    width: parent.width - Theme.space3 * 2
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.modelData.name
                    font.weight: Font.Medium
                }
                HoverHandler { id: cellHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: cellTap; onTapped: win.launch(cell.modelData) }
                // clic derecho: abrir, fijar en el dock o desinstalar
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: ev => {
                        const p = cell.mapToItem(card, ev.position.x, ev.position.y)
                        appMenu.entry = cell.modelData
                        appMenu.x = Math.min(p.x, card.width - appMenu.width - Theme.space3)
                        appMenu.y = Math.min(p.y, card.height - appMenu.height - Theme.space3)
                        appMenu.visible = true
                    }
                }
            }
        }

        // Sin resultados / modo Ribbit
        Column {
            anchors.centerIn: grid
            width: grid.width
            spacing: Theme.space3
            visible: win.results.length === 0
            RibbitOrb { anchors.horizontalCenter: parent.horizontalCenter; size: 64; state: win.askMode ? "escuchando" : "quieto" }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: win.askMode ? "Enter para preguntar a Ribbit AI" : "Sin resultados para «" + win.query + "»"
                font.weight: Font.Medium
            }
            Txt {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                visible: !win.askMode
                text: "Escribe ? al inicio para preguntarle a Ribbit AI"
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }
        }

        // menú de una app (clic derecho)
        Rectangle {
            id: appMenu
            property var entry: null
            visible: false
            z: 50
            width: 230
            height: amc.implicitHeight + Theme.space2 * 2
            radius: Theme.radiusLg
            color: Qt.alpha(Theme.glassBase, 0.97)
            border.width: 1; border.color: Theme.borderSpecular
            Connections { target: win; function onOpenChanged() { appMenu.visible = false } }
            Column {
                id: amc
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                Repeater {
                    model: [
                        { t: "Abrir", i: "media-playback-start-symbolic", a: () => win.launch(appMenu.entry) },
                        { t: appMenu.entry && Pins.has(appMenu.entry.id) ? "Quitar del dock" : "Fijar en el dock", i: "view-pin-symbolic", a: () => Pins.toggle(appMenu.entry.id) },
                        { t: "Desinstalar…", i: "user-trash-symbolic", a: () => win.uninstall(appMenu.entry), danger: true }
                    ]
                    Rectangle {
                        required property var modelData
                        width: amc.width; height: 38; radius: Theme.radiusMd
                        color: amh.hovered ? Theme.hoverTint : "transparent"
                        Row {
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.danger ? Theme.error : Theme.textPrimary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 170; text: modelData.t; elide: Text.ElideRight; color: modelData.danger ? Theme.error : Theme.textPrimary }
                        }
                        HoverHandler { id: amh; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { appMenu.visible = false; modelData.a() } }
                    }
                }
            }
        }

        // ── Pie ──
        Rectangle {
            id: footerSep
            x: card.pad
            width: card.width - card.pad * 2
            height: 1
            anchors.bottom: footer.top
            anchors.bottomMargin: Theme.space4
            color: Theme.borderSpecular
            opacity: 0.6
        }
        Item {
            id: footer
            x: card.pad
            width: card.width - card.pad * 2
            height: 40
            anchors.bottom: parent.bottom
            anchors.bottomMargin: card.pad

            Rectangle {
                id: avatar
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accentPurple }
                    GradientStop { position: 1.0; color: Theme.accentCyan }
                }
                Image {
                    anchors.centerIn: parent
                    width: 22; height: 22
                    source: Qt.resolvedUrl("../../assets/rana-blanca.png")
                    sourceSize: Qt.size(44, 44)
                    smooth: true
                }
            }
            Column {
                anchors { left: avatar.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                width: 200
                Txt { width: parent.width; text: win.userName; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: "En línea"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            }

            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space2
                GlassButton { icon: "settings"; text: "Ajustes"; onClicked: win.openSettings() }
                GlassButton { icon: "power"; text: "Apagar"; onClicked: Overlays.open("session") }
            }
        }
    }
}
