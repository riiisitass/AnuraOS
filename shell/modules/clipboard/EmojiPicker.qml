import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"
import "../popovers"

// Panel de emojis (Super + .): buscador en español, pestañas por grupo y recientes.
// Elegir uno lo copia y lo pega en la app que estaba al frente; con Mayús solo lo copia.
// Los datos (Unicode + nombres CLDR en español) están en assets/emoji.json.
PopoverCard {
    id: pop
    name: "emoji"
    title: "Emojis"
    cardWidth: 420
    centered: true
    keyboard: true

    property var groups: []            // [{ g, e: [[emoji, nombre, palabras]] }]
    property int tab: 0                 // 0 = recientes, 1.. = grupos
    property string query: ""
    property var recent: []
    readonly property string recentPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/emoji-recientes.json"

    function norm(s) { return s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase() }
    readonly property var shown: {
        const q = norm(query.trim())
        if (q) {
            const out = []
            for (const g of groups) for (const e of g.e) {
                if (norm(e[1]).includes(q) || norm(e[2]).split(" ").some(w => w.startsWith(q))) out.push(e)
                if (out.length >= 160) return out
            }
            return out
        }
        if (tab === 0) return recent.map(c => [c, "", ""])
        return groups[tab - 1]?.e ?? []
    }

    FileView { path: Qt.resolvedUrl("../../assets/emoji.json"); onLoaded: { try { pop.groups = JSON.parse(text()) } catch (e) { /* sin la lista quedan los recientes */ } } }
    FileView {
        id: recentFile
        path: pop.recentPath
        printErrors: false
        onLoaded: { try { pop.recent = JSON.parse(text()) } catch (e) { /* sin recientes: abre la primera categoría */ } if (pop.recent.length === 0) pop.tab = 1 }
        onLoadFailed: pop.tab = 1
    }

    property bool onlyCopy: false
    function pick(ch) {
        recent = [ch].concat(recent.filter(c => c !== ch)).slice(0, 32)
        recentFile.setText(JSON.stringify(recent))
        const paste = onlyCopy ? "" : '; sleep 0.25; hyprctl dispatch "hl.dsp.send_shortcut({ mods = \\"CTRL\\", key = \\"V\\" })" >/dev/null'
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy' + paste, "sh", ch])
        onlyCopy = false
        Overlays.close()
    }

    onOpenChanged: if (open) { query = ""; search.text = ""; grid.currentIndex = 0; search.forceActiveFocus() }

    ClipTabs { current: "emoji" }

    // buscador
    Rectangle {
        width: parent.width; height: 40; radius: Theme.radiusMd
        color: Theme.surfaceHigh
        border.width: 1; border.color: search.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
        Icon { id: lupa; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.textSecondary }
        TextInput {
            id: search
            anchors { left: lupa.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
            clip: true
            onTextChanged: { pop.query = text; grid.currentIndex = 0 }
            Keys.onRightPressed: grid.moveCurrentIndexRight()
            Keys.onLeftPressed: grid.moveCurrentIndexLeft()
            Keys.onDownPressed: grid.moveCurrentIndexDown()
            Keys.onUpPressed: grid.moveCurrentIndexUp()
            Keys.onTabPressed: event => { if (event.modifiers & Qt.ControlModifier) { Overlays.open("clipboard"); return } pop.tab = (pop.tab + 1) % (pop.groups.length + 1); grid.currentIndex = 0 }
            function use(event) { if (pop.shown.length) { pop.onlyCopy = !!(event.modifiers & Qt.ShiftModifier); pop.pick(pop.shown[grid.currentIndex][0]) } }
            Keys.onReturnPressed: event => use(event)
            Keys.onEnterPressed: event => use(event)      // el del teclado numérico
            Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: search.text === ""; text: "Buscar: corazón, risa, gato, fiesta…"; color: Theme.textSecondary; elide: Text.ElideRight }
        }
    }

    // pestañas: recientes y un emoji por grupo
    Row {
        visible: pop.query.trim() === ""
        width: parent.width
        spacing: 2
        Repeater {
            model: [["Recientes", ""]].concat(pop.groups.map(g => [g.g, g.e[0][0]]))
            Rectangle {
                required property var modelData
                required property int index
                width: (pop.cardWidth - Theme.space4 * 2 - 2 * 9) / 10; height: 34; radius: Theme.radiusSm
                color: pop.tab === index ? Theme.tonalContainer : th.hovered ? Theme.hoverTint : "transparent"
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Txt { visible: parent.index > 0; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; font.family: "Noto Color Emoji"; font.pixelSize: 18; verticalAlignment: Text.AlignVCenter }
                Icon { visible: parent.index === 0; anchors.centerIn: parent; themeName: "document-open-recent-symbolic"; size: 18 }
                HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { pop.tab = parent.index; grid.currentIndex = 0 } }
            }
        }
    }
    Txt {
        width: parent.width
        text: pop.query.trim() ? (pop.shown.length ? pop.shown.length + " resultados" : "Nada con «" + pop.query.trim() + "»")
            : pop.tab === 0 ? (pop.recent.length ? "Recientes" : "Aún no usas emojis: aquí quedarán los últimos")
            : pop.groups[pop.tab - 1]?.g ?? ""
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
    }

    GridView {
        id: grid
        width: parent.width; height: 6 * 44
        cellWidth: Math.floor(width / 9); cellHeight: 44
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: pop.shown
        // los ~1900 emojis reciclan sus celdas al desplazarse en vez de crearlas y destruirlas
        reuseItems: true
        highlightFollowsCurrentItem: true
        delegate: Rectangle {
            required property var modelData
            required property int index
            width: grid.cellWidth - 2; height: grid.cellHeight - 2; radius: Theme.radiusSm
            color: GridView.isCurrentItem ? Qt.alpha(Theme.accentPurple, 0.3) : eh.hovered ? Theme.hoverTint : "transparent"
            Txt { anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[0]; font.family: "Noto Color Emoji"; font.pixelSize: 26; verticalAlignment: Text.AlignVCenter }
            HoverHandler { id: eh; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) { grid.currentIndex = parent.index; pop.hoverName = parent.modelData[1] } }
            TapHandler { onTapped: pop.pick(parent.modelData[0]) }
        }
    }
    property string hoverName: ""
    // vista previa: el emoji elegido en grande con su nombre en español
    Item {
        readonly property var cur: pop.shown[grid.currentIndex]
        width: parent.width; height: 44
        Rectangle {
            id: bigBox
            visible: !!parent.cur
            width: 44; height: 44; radius: Theme.radiusMd
            color: Theme.surfaceHigh; border.width: 1; border.color: Theme.borderSpecular
            Txt { anchors.centerIn: parent; width: implicitWidth; text: parent.parent.cur?.[0] ?? ""; font.family: "Noto Color Emoji"; font.pixelSize: 30; verticalAlignment: Text.AlignVCenter }
        }
        Column {
            anchors { left: bigBox.visible ? bigBox.right : parent.left; leftMargin: bigBox.visible ? Theme.space3 : 0; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 2
            Txt { visible: !!parent.parent.cur; width: parent.width; text: parent.parent.cur?.[1] ?? ""; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Txt { width: parent.width; text: "Enter pega · Mayús+Enter solo copia · Tab cambia de grupo"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
        }
    }
}
