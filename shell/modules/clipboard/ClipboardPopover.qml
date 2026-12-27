import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"
import "../popovers"

// Portapapeles (Figma Frame 29): historial de cliphist con buscador, fijar,
// borrar y copiar al hacer clic. Los fijados se guardan en
// ~/.local/state/anura/clipboard-pins.json y van siempre arriba.
// Sin cliphist muestra un estado vacío con la instrucción para instalarlo.
PopoverCard {
    id: pop
    name: "clipboard"
    actionText: entries.length > 0 ? "Limpiar" : ""
    onAction: clearAll()
    title: entries.length > 0 ? "Portapapeles · " + entries.length : "Portapapeles"
    cardWidth: 420
    centered: true            // mismo lugar y ancho que los emojis: las pestañas cambian entre los dos
    keyboard: true

    property var entries: []          // [{ id, text }]
    property var pins: []             // textos fijados
    property int thumbs: 0            // sube cuando hay miniaturas nuevas
    readonly property string thumbDir: Quickshell.env("XDG_RUNTIME_DIR") + "/anura-clip"
    property bool available: true
    property string query: ""

    readonly property string pinsPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura/clipboard-pins.json"

    function kindOf(t) {
        if (/^https?:\/\//.test(t)) return "link"
        if (/^binary data|\[\[ binary/i.test(t)) return "image"
        // código: un comando o una ruta (con / . = ~ - o una orden conocida al inicio), no cualquier frase corta
        if (/^[\w.\/~-]+( [-\w.\/~"'=]+)*$/.test(t) && t.length < 80 && !t.includes("  ")
            && (/[\/=~]|(^|\s)--?\w|\.\w+$/.test(t) || /^(sudo|cd|ls|git|pacman|yay|paru|flatpak|systemctl|cat|cp|mv|rm|mkdir|nano|vim|python3?|npm|curl|wget|ssh|hyprctl|qs)\b/.test(t))) return "code"
        return "text"
    }
    function norm(s) { return s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase() }

    readonly property var visibleEntries: {
        const q = norm(query.trim())
        const pinned = pins.map(p => ({ key: "fijo:" + p.v, id: "", text: p.v, full: p.t, pinned: true }))
        const rest = entries.filter(e => !pins.some(p => p.v === e.text)).map(e => ({ key: e.id, id: e.id, text: e.text, pinned: false }))
        return pinned.concat(rest).filter(e => q === "" || norm(e.text).includes(q)).slice(0, 60)
    }

    function refresh() { listProc.running = true }
    // elegir una entrada la copia y la pega en la app que estaba al frente (como Win+V);
    // con Mayús solo la copia
    property bool onlyCopy: false
    function copy(e) {
        const paste = onlyCopy ? "" : '; sleep 0.25; hyprctl dispatch "hl.dsp.send_shortcut({ mods = \\"CTRL\\", key = \\"V\\" })" >/dev/null'
        if (e.id !== "") Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy' + paste, "sh", e.id])
        else Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy' + paste, "sh", e.full])
        onlyCopy = false
        Overlays.close()
    }
    function remove(e) {
        if (e.pinned) { togglePin(e); return }
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete; rm -f -- "$3/$1.png"', "sh", e.id, e.text, thumbDir])
        entries = entries.filter(x => x.id !== e.id)
    }
    function togglePin(e) {
        if (e.pinned) { savePins(pins.filter(p => p.v !== e.text)); return }
        pinProc.preview = e.text; pinProc.entry = e.id; pinProc.running = true
    }
    function savePins(l) { pins = l; pinsFile.setText(JSON.stringify(l)) }
    // la lista de cliphist trae solo los primeros 100 caracteres: al fijar se guarda el texto completo
    // (antes se fijaba el recorte y al pegarlo faltaba el resto)
    Process {
        id: pinProc
        property string preview: ""
        property string entry: ""
        command: ["sh", "-c", 'cliphist decode "$1" | head -c 100001', "sh", entry]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length > 100000) { Notifs.toast("No se pudo fijar", "El texto es demasiado largo", "dialog-warning-symbolic"); return }
                if (text !== "") pop.savePins([{ v: pinProc.preview, t: text }].concat(pop.pins).slice(0, 20))
            }
        }
    }
    function clearAll() {
        // con sus miniaturas: las imágenes borradas seguían en la carpeta de la sesión
        Quickshell.execDetached(["sh", "-c", 'cliphist wipe; rm -rf -- "$1"', "vaciar", thumbDir])
        entries = []
    }

    onOpenChanged: if (open) { query = ""; search.text = ""; refresh(); search.forceActiveFocus() }

    Process {
        id: listProc
        // las imágenes copiadas se decodifican a miniaturas (una vez cada una) para verlas en la lista
        command: ["sh", "-c", 'command -v cliphist >/dev/null || exit 127; d="$XDG_RUNTIME_DIR/anura-clip"; mkdir -p "$d"; cliphist list | head -n 200 | tee "$d/lista" ; grep -aE "binary data" "$d/lista" | head -n 30 | while IFS="$(printf "\\t")" read -r id rest; do [ -s "$d/$id.png" ] || printf "%s\\t%s\\n" "$id" "$rest" | cliphist decode > "$d/$id.png" 2>/dev/null; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    const i = line.indexOf("\t")
                    if (i > 0) out.push({ id: line.slice(0, i), text: line.slice(i + 1) })
                }
                pop.entries = out
            }
        }
        onExited: code => { pop.available = code !== 127; pop.thumbs++ }
    }

    FileView {
        id: pinsFile
        path: pop.pinsPath
        printErrors: false
        onLoaded: { try { pop.pins = JSON.parse(text()).map(p => typeof p === "string" ? { v: p, t: p } : p).filter(p => pop.kindOf(p.v) !== "image") } catch (e) { pop.pins = [] } }
        onSaveFailed: Quickshell.execDetached(["mkdir", "-p", pop.pinsPath.replace(/\/[^\/]*$/, "")])
    }

    ClipTabs { current: "clipboard" }

    // Buscador
    Rectangle {
        width: parent.width
        height: Theme.hitSize
        radius: Theme.radiusMd
        color: Theme.surfaceHigh
        border.width: 1
        border.color: search.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
        Icon { id: lupa; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; color: Theme.textSecondary }
        TextInput {
            id: search
            anchors { left: lupa.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            color: Theme.textPrimary
            font.family: Theme.fontUi
            font.pixelSize: Theme.bodySize
            clip: true
            onTextChanged: { pop.query = text; list.currentIndex = 0 }
            Keys.onTabPressed: event => { if (event.modifiers & Qt.ControlModifier) Overlays.open("emoji"); else event.accepted = false }
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            function use(event) { if (pop.visibleEntries.length) { pop.onlyCopy = !!(event.modifiers & Qt.ShiftModifier); pop.copy(pop.visibleEntries[list.currentIndex]) } }
            Keys.onReturnPressed: event => use(event)
            Keys.onEnterPressed: event => use(event)      // el del teclado numérico
            Txt {
                anchors.fill: parent
                visible: search.text === ""
                text: "Buscar…"
                color: Theme.textSecondary
            }
        }
    }

    // Estado vacío / sin cliphist
    Column {
        width: parent.width
        visible: pop.visibleEntries.length === 0
        spacing: Theme.space2
        topPadding: Theme.space4
        bottomPadding: Theme.space4
        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "copy"; size: 32; color: Theme.textSecondary }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; font.weight: Font.Medium
            text: !pop.available ? "Historial no disponible" : pop.query !== "" ? "Sin coincidencias" : "El portapapeles está vacío"
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
            wrapMode: Text.WordWrap; maximumLineCount: 2
            text: !pop.available ? "Instala cliphist para guardar lo que copias" : "Lo que copies aparecerá aquí"
        }
    }

    ListView {
        id: list
        width: parent.width
        height: Math.min(contentHeight, 400)
        visible: pop.visibleEntries.length > 0
        clip: true
        spacing: Theme.space2
        boundsBehavior: Flickable.StopAtBounds
        // solo cambia lo que cambió: al borrar o fijar, las demás filas se corren en vez de rehacerse todas
        model: ScriptModel { values: pop.visibleEntries; objectProp: "key" }
        add: ListAdd {}
        remove: ListRemove {}
        displaced: ListMove {}
        highlightFollowsCurrentItem: false

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property string kind: pop.kindOf(modelData.text)
            width: list.width
            height: row.kind === "image" && thumb.status === Image.Ready ? 96 : Math.max(52, txt.implicitHeight + Theme.space3 * 2)
            radius: Theme.radiusMd
            color: list.currentIndex === index || hover.hovered ? Theme.tonalContainer : Theme.hoverTint
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            border.width: 1
            border.color: "transparent"

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) list.currentIndex = row.index }
            TapHandler { onTapped: pop.copy(row.modelData) }

            Rectangle {
                id: kindBadge
                x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28; radius: Theme.radiusXs
                color: Theme.surfaceHigh
                border.width: 1; border.color: Theme.borderSpecular
                Icon {
                    anchors.centerIn: parent; size: 16
                    themeName: row.kind === "link" ? "insert-link-symbolic"
                             : row.kind === "image" ? "image-x-generic-symbolic"
                             : row.kind === "code" ? "utilities-terminal-symbolic" : "text-x-generic-symbolic"
                }
            }

            Rectangle {
                id: codeBg
                visible: row.kind === "code"
                anchors { left: kindBadge.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                width: Math.min(txt.implicitWidth + Theme.space3 * 2, actions.x - x - Theme.space2)
                height: 28; radius: Theme.radiusXs
                color: Theme.sunken(0.35)
            }
            Image {
                id: thumb
                visible: row.kind === "image" && status === Image.Ready
                anchors { left: kindBadge.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                height: 80; width: Math.min(220, implicitWidth * 80 / Math.max(1, implicitHeight))
                fillMode: Image.PreserveAspectFit
                asynchronous: true; cache: false
                sourceSize.height: 160
                source: row.kind === "image" && row.modelData.id ? "file://" + pop.thumbDir + "/" + row.modelData.id + ".png" : ""
            }
            Txt {
                id: txt
                visible: !thumb.visible
                anchors { left: kindBadge.right; leftMargin: Theme.space3 + (row.kind === "code" ? Theme.space3 : 0); right: actions.left; rightMargin: Theme.space2 + (row.kind === "code" ? Theme.space3 : 0); verticalCenter: parent.verticalCenter }
                text: row.modelData.text
                textFormat: Text.PlainText
                wrapMode: row.kind === "text" ? Text.Wrap : Text.NoWrap
                maximumLineCount: row.kind === "text" ? 3 : 1
                font.family: row.kind === "code" ? Theme.fontMono : Theme.fontUi
                font.pixelSize: row.kind === "code" ? Theme.monoSize : Theme.bodySize
                color: row.kind === "code" ? Theme.textMono : row.kind === "link" ? Theme.accentCyan : Theme.textPrimary
            }

            Row {
                id: actions
                anchors { right: parent.right; rightMargin: Theme.space2; top: parent.top; topMargin: Theme.space2 }
                spacing: 2
                opacity: hover.hovered || row.modelData.pinned ? 1 : 0.45
                IslandButton {
                    width: 24; height: 24; padding: 5
                    visible: row.kind !== "image"       // solo se fija texto
                    onClicked: pop.togglePin(row.modelData)
                    Icon { name: "pin"; size: 14; color: row.modelData.pinned ? Theme.accentPurple : Theme.textSecondary }
                }
                IslandButton {
                    width: 24; height: 24; padding: 5
                    onClicked: pop.remove(row.modelData)
                    Icon { name: "close"; size: 14; color: Theme.textSecondary }
                }
            }
        }
    }
}
