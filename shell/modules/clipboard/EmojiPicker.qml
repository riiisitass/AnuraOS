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

    // tono de piel: solo en los emojis de una persona o una mano (los de familias quedan como vienen)
    readonly property var tones: ["", "\u{1F3FB}", "\u{1F3FC}", "\u{1F3FD}", "\u{1F3FE}", "\u{1F3FF}"]
    readonly property var skin: [[0x261D, 0x261D], [0x26F9, 0x26F9], [0x270A, 0x270D], [0x1F385, 0x1F385], [0x1F3C2, 0x1F3C4], [0x1F3C7, 0x1F3C7], [0x1F3CA, 0x1F3CC], [0x1F442, 0x1F443],
        [0x1F446, 0x1F450], [0x1F466, 0x1F469], [0x1F46B, 0x1F46E], [0x1F470, 0x1F478], [0x1F47C, 0x1F47C], [0x1F481, 0x1F483], [0x1F485, 0x1F487], [0x1F4AA, 0x1F4AA], [0x1F574, 0x1F575],
        [0x1F57A, 0x1F57A], [0x1F590, 0x1F590], [0x1F595, 0x1F596], [0x1F645, 0x1F647], [0x1F64B, 0x1F64F], [0x1F6A3, 0x1F6A3], [0x1F6B4, 0x1F6B6], [0x1F6C0, 0x1F6C0], [0x1F6CC, 0x1F6CC],
        [0x1F90C, 0x1F90C], [0x1F90F, 0x1F90F], [0x1F918, 0x1F91F], [0x1F926, 0x1F926], [0x1F930, 0x1F939], [0x1F93D, 0x1F93E], [0x1F977, 0x1F977], [0x1F9B5, 0x1F9B6], [0x1F9B8, 0x1F9B9],
        [0x1F9BB, 0x1F9BB], [0x1F9CD, 0x1F9CF], [0x1F9D1, 0x1F9DD], [0x1FAC3, 0x1FAC5], [0x1FAF0, 0x1FAF8]]
    function toned(ch) {
        if (!Prefs.emojiTone || (tab === 0 && !query.trim())) return ch
        // caracteres enteros: aquí Array.from parte en dos los que no caben en 16 bits (casi todos los emojis)
        const cp = ch.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]|[^]/g) || [], at = cp.map(c => skin.some(r => c.codePointAt(0) >= r[0] && c.codePointAt(0) <= r[1]))
        if (!at[0] || at.filter(x => x).length !== 1) return ch
        const rest = cp.slice(1)
        if (rest[0] === "\uFE0F") rest.shift()      // el tono reemplaza a la marca de «a color»
        return cp[0] + tones[Prefs.emojiTone] + rest.join("")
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
            function use(event) { if (pop.shown.length) { pop.onlyCopy = !!(event.modifiers & Qt.ShiftModifier); pop.pick(pop.toned(pop.shown[grid.currentIndex][0])) } }
            Keys.onReturnPressed: event => use(event)
            Keys.onEnterPressed: event => use(event)      // el del teclado numérico
            Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: search.text === ""; text: "Buscar: corazón, risa, gato, fiesta…"; color: Theme.textSecondary; elide: Text.ElideRight }
        }
    }

    // pestañas: recientes y un emoji por grupo
    Item {
        // al buscar se apagan sin quitarse: así el panel no cambia de alto mientras escribes
        readonly property bool on: pop.query.trim() === ""
        enabled: on; opacity: on ? 1 : 0.35
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        width: parent.width; height: 34
        Rectangle {
            readonly property real step: (pop.cardWidth - Theme.space4 * 2 - 2 * 9) / 10
            width: step; height: 34; radius: Theme.radiusSm
            x: pop.tab * (step + 2)
            color: Theme.tonalContainer
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: 0.6; epsilon: 0.1 } }
        }
        Row {
        spacing: 2
        Repeater {
            model: [["Recientes", ""]].concat(pop.groups.map(g => [g.g, g.e[0][0]]))
            Rectangle {
                required property var modelData
                required property int index
                width: (pop.cardWidth - Theme.space4 * 2 - 2 * 9) / 10; height: 34; radius: Theme.radiusSm
                color: pop.tab !== index && th.hovered ? Theme.hoverTint : "transparent"
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Txt { visible: parent.index > 0; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData[1]; font.family: "Noto Color Emoji"; font.pixelSize: 18; verticalAlignment: Text.AlignVCenter }
                Icon { visible: parent.index === 0; anchors.centerIn: parent; themeName: "document-open-recent-symbolic"; size: 18 }
                HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { pop.tab = parent.index; grid.currentIndex = 0 } }
            }
        }
        }
    }
    Item {
    width: parent.width; height: 24
    // tono de piel, donde hay personas y manos
    Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        visible: pop.tab === 2 || pop.query.trim() !== ""
        spacing: 2
        Repeater {
            model: ["#FFCC22", "#F7DECE", "#F3D2A2", "#D5AB88", "#AF7E57", "#7C533E"]
            Item {
                id: dot
                required property string modelData
                required property int index
                readonly property bool on: Prefs.emojiTone === index
                width: 24; height: 24
                Rectangle {
                    anchors.centerIn: parent
                    width: 14; height: 14; radius: 7; color: dot.modelData
                    scale: dotHover.hovered ? 1.15 : 1
                    Behavior on scale { NumberAnimation { duration: Motion.fast } }
                }
                Rectangle { visible: dot.on; anchors.centerIn: parent; width: 20; height: 20; radius: 10; color: "transparent"; border.width: 2; border.color: Theme.accentPurple }
                HoverHandler { id: dotHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Prefs.set("emojiTone", dot.index) }
                Accessible.role: Accessible.RadioButton
                Accessible.name: "Tono de piel " + (index + 1)
                Accessible.checked: on
            }
        }
    }
    Txt {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 160
        text: pop.query.trim() ? (pop.shown.length ? pop.shown.length + (pop.shown.length === 1 ? " resultado" : " resultados") : "Sin resultados para «" + pop.query.trim() + "»")
            : pop.tab === 0 ? (pop.recent.length ? "Recientes" : "Los emojis que uses aparecerán aquí")
            : pop.groups[pop.tab - 1]?.g ?? ""
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
    }
    }

    Item {
    width: parent.width; height: 6 * 44
    ScrollThumb { flick: grid; z: 1; anchors { right: parent.right; rightMargin: -10 } }
    Column {
        anchors.centerIn: parent
        visible: grid.count === 0
        spacing: Theme.space2
        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: pop.query.trim() ? "system-search-symbolic" : "document-open-recent-symbolic"; size: 28; opacity: 0.5 }
        Txt { width: implicitWidth; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.textSecondary; text: pop.query.trim() ? "Prueba con otra palabra" : "Los emojis que elijas aparecerán aquí" }
    }
    GridView {
        id: grid
        anchors.fill: parent
        cellWidth: Math.floor(width / 9); cellHeight: 44
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: pop.shown
        // los ~1900 emojis reciclan sus celdas al desplazarse en vez de crearlas y destruirlas
        reuseItems: true
        highlightFollowsCurrentItem: true
        // una marca que se desliza de un emoji a otro, con el puntero o las flechas
        highlightMoveDuration: Motion.press
        highlight: Rectangle { visible: grid.count > 0; width: grid.cellWidth - 2; height: grid.cellHeight - 2; radius: Theme.radiusSm; color: Qt.alpha(Theme.accentPurple, 0.3) }
        delegate: Rectangle {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth - 2; height: grid.cellHeight - 2; radius: Theme.radiusSm
            color: "transparent"
            Txt { anchors.centerIn: parent; scale: cell.GridView.isCurrentItem ? 1.14 : 1
                  Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
                  width: implicitWidth; text: pop.toned(parent.modelData[0]); font.family: "Noto Color Emoji"; font.pixelSize: 26; verticalAlignment: Text.AlignVCenter }
            HoverHandler { id: eh; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) { grid.currentIndex = parent.index; pop.hoverName = parent.modelData[1] } }
            TapHandler { onTapped: pop.pick(pop.toned(parent.modelData[0])) }
        }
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
            Txt { id: big; onTextChanged: if (pop.shown.length) bigHop.restart(); anchors.centerIn: parent; width: implicitWidth; text: pop.toned(parent.parent.cur?.[0] ?? ""); font.family: "Noto Color Emoji"; font.pixelSize: 30; verticalAlignment: Text.AlignVCenter }
            Hop { id: bigHop; target: big }
        }
        Column {
            anchors { left: bigBox.visible ? bigBox.right : parent.left; leftMargin: bigBox.visible ? Theme.space3 : 0; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 2
            Txt { visible: !!parent.parent.cur; width: parent.width; text: parent.parent.cur?.[1] ?? ""; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Txt { width: parent.width; text: "Enter pega · Mayús+Enter copia · Tab cambia de grupo"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight }
        }
    }
}
