import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Lanzador dividido (Figma Frame 24): búsqueda arriba, lista a la izquierda y
// vista previa a la derecha. ↑/↓ mueven, Enter abre, Tab pasa a las acciones,
// «? texto» lleva la pregunta a Ribbit AI, Esc cierra.
OverlayWindow {
    id: win
    name: "launcher"

    // ── Datos ───────────────────────────────────────────────
    readonly property var allApps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .slice().sort((a, b) => a.name.localeCompare(b.name, "es"))

    function norm(s) { return (s || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "") }

    readonly property string query: search.text.trim()
    readonly property bool askMode: search.text.startsWith("?")
    readonly property var results: {
        if (askMode) return []
        const q = norm(query)
        if (!q) return allApps
        const scored = []
        for (const e of allApps) {
            const n = norm(e.name)
            let s = n.startsWith(q) ? 0 : n.includes(q) ? 1
                  : (norm(e.genericName).includes(q) || norm(e.comment).includes(q)
                     || (e.keywords || []).some(k => norm(k).includes(q))) ? 2 : -1
            if (s >= 0) scored.push({ e: e, s: s })
        }
        return scored.sort((a, b) => a.s - b.s).map(x => x.e)
    }
    property int current: 0
    readonly property var selected: results.length ? results[Math.min(current, results.length - 1)] : null
    property int actionFocus: -1      // -1 lista · 0 Abrir · 1 Fijar

    onResultsChanged: { current = 0; actionFocus = -1 }
    onOpenChanged: if (open) { search.text = ""; current = 0; actionFocus = -1; search.forceActiveFocus() }

    function launch(e) {
        if (!e) return
        e.execute()
        Overlays.close()
    }
    function askRibbit() {
        Ribbit.draft = search.text.replace(/^\?\s*/, "")
        Overlays.open("ribbit-capsule")
    }

    // ── Tarjeta ─────────────────────────────────────────────
    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: 720
        height: 460
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // Búsqueda
        Item {
            id: header
            x: Theme.space4; y: Theme.space4
            width: parent.width - Theme.space4 * 2
            height: 44

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: Theme.hoverTint
                border.width: 1
                border.color: search.activeFocus ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.borderSpecular
            }
            Icon {
                id: lupa
                anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                name: "search"
            }
            TextInput {
                id: search
                anchors { left: lupa.right; leftMargin: Theme.space3; right: escChip.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize + 2
                color: Theme.textPrimary
                selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                clip: true
                Txt {
                    anchors.fill: parent
                    visible: !search.text
                    text: "Buscar apps…  (escribe ? para preguntar a Ribbit)"
                    color: Theme.textSecondary
                    font.pixelSize: Theme.bodySize + 2
                }
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Down) { win.actionFocus = -1; win.current = Math.min(win.current + 1, win.results.length - 1); list.positionViewAtIndex(win.current, ListView.Contain); ev.accepted = true }
                    else if (ev.key === Qt.Key_Up) { win.actionFocus = -1; win.current = Math.max(win.current - 1, 0); list.positionViewAtIndex(win.current, ListView.Contain); ev.accepted = true }
                    else if (ev.key === Qt.Key_Tab) { win.actionFocus = win.actionFocus >= 1 ? -1 : win.actionFocus + 1; ev.accepted = true }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        if (win.askMode) win.askRibbit()
                        else if (win.actionFocus === 1 && win.selected) Pins.toggle(win.selected.id)
                        else win.launch(win.selected)
                        ev.accepted = true
                    }
                }
            }
            Rectangle {
                id: escChip
                anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                width: escTxt.implicitWidth + Theme.space3; height: 24
                radius: Theme.radiusXs
                color: Theme.hoverTint
                border.width: 1; border.color: Theme.borderSpecular
                Txt { id: escTxt; anchors.centerIn: parent; text: "Esc"; width: implicitWidth; font.family: Theme.fontMono; font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
            }
        }

        // Lista (izquierda)
        ListView {
            id: list
            x: Theme.space4
            y: header.y + header.height + Theme.space3
            width: 300
            height: footer.y - y - Theme.space2
            clip: true
            model: win.results
            currentIndex: win.current
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            highlightFollowsCurrentItem: false

            delegate: Item {
                id: rowItem
                required property var modelData
                required property int index
                readonly property bool sel: index === win.current
                width: list.width
                height: 40

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusXs + 2
                    color: rowItem.sel ? Qt.alpha(Theme.accentPurple, 0.22) : rowHover.hovered ? Theme.hoverTint : "transparent"
                    border.width: rowItem.sel ? 1 : 0
                    border.color: Qt.alpha(Theme.accentPurple, 0.55)
                    Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                }
                Icon {
                    id: appIcon
                    anchors { left: parent.left; leftMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    themeName: rowItem.modelData.icon || "application-x-executable"
                    size: 28
                }
                Txt {
                    anchors { left: appIcon.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    text: rowItem.modelData.name
                    font.weight: rowItem.sel ? Font.DemiBold : Font.Normal
                }
                HoverHandler { id: rowHover }
                TapHandler {
                    onTapped: { win.current = rowItem.index; win.actionFocus = -1 }
                    onDoubleTapped: win.launch(rowItem.modelData)
                }
            }

            Txt {
                anchors.centerIn: parent
                width: parent.width - Theme.space6
                horizontalAlignment: Text.AlignHCenter
                visible: win.results.length === 0
                text: win.askMode ? "Enter para preguntar a Ribbit AI" : "Sin resultados para «" + win.query + "»"
                color: Theme.textSecondary
            }
        }

        // Separador vertical
        Rectangle {
            x: list.x + list.width + Theme.space3
            y: list.y
            width: 1; height: list.height
            color: Theme.borderSpecular
        }

        // Vista previa (derecha)
        Item {
            id: preview
            x: list.x + list.width + Theme.space6
            y: list.y
            width: card.width - x - Theme.space4
            height: list.height

            // Pregunta a Ribbit
            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.space3
                visible: win.askMode
                RibbitOrb { anchors.horizontalCenter: parent.horizontalCenter; size: 72; state: "escuchando" }
                Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Preguntar a Ribbit AI"; font.pixelSize: Theme.titleSize - 4; font.weight: Font.DemiBold }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 3
                    text: search.text.replace(/^\?\s*/, "") || "Escribe tu pregunta después del «?»"
                    color: Theme.textSecondary
                }
                GlassButton { anchors.horizontalCenter: parent.horizontalCenter; text: "Preguntar"; accent: true; onClicked: win.askRibbit() }
            }

            // App seleccionada
            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.space3
                visible: !win.askMode && win.selected !== null

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    themeName: win.selected ? (win.selected.icon || "application-x-executable") : ""
                    size: 96
                }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: win.selected ? win.selected.name : ""
                    font.pixelSize: Theme.titleSize
                    font.weight: Font.DemiBold
                }
                Txt {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; maximumLineCount: 3
                    text: win.selected ? (win.selected.comment || win.selected.genericName || "Aplicación") : ""
                    color: Theme.textSecondary
                }
                Item { width: 1; height: Theme.space2 }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.space2
                    GlassButton {
                        text: "Abrir"; accent: true
                        focused: win.actionFocus === 0
                        onClicked: win.launch(win.selected)
                    }
                    GlassButton {
                        readonly property bool pinned: win.selected ? Pins.has(win.selected.id) : false
                        text: pinned ? "Quitar del dock" : "Fijar en el dock"
                        icon: "pin"
                        focused: win.actionFocus === 1
                        onClicked: if (win.selected) Pins.toggle(win.selected.id)
                    }
                }
            }
        }

        // Pie con atajos
        Row {
            id: footer
            anchors { left: parent.left; leftMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space3 }
            spacing: Theme.space4
            height: 20
            Repeater {
                model: [["↵", "Abrir"], ["Tab", "Acciones"], ["?", "Preguntar a Ribbit AI"], ["Esc", "Cerrar"]]
                Row {
                    required property var modelData
                    spacing: Theme.space1 + 2
                    Rectangle {
                        width: k.implicitWidth + Theme.space2; height: 20
                        radius: 5
                        color: Theme.hoverTint
                        border.width: 1; border.color: Theme.borderSpecular
                        Txt { id: k; anchors.centerIn: parent; text: modelData[0]; width: implicitWidth; font.family: Theme.fontMono; font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
                    }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; width: implicitWidth; font.pixelSize: Theme.labelSize + 1; color: Theme.textSecondary }
                }
            }
        }
    }
}
