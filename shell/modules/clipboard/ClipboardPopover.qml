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
    // vaciar no se puede deshacer: el primer clic pregunta y el segundo (en 3 s) borra; lo fijado se queda
    property bool sure: false
    Timer { id: unsure; interval: 3000; onTriggered: pop.sure = false }
    actionText: entries.length === 0 ? "" : sure ? "¿Borrar todo? Confirmar" : "Limpiar"
    onAction: { if (!sure) { sure = true; unsure.restart(); return } sure = false; clearAll() }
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
    // «[[ binary data 33 KiB png 600x400 ]]» → «600 × 400 · 33 KB»
    function imageInfo(t) {
        const m = t.match(/binary data ([\d.]+) (\w+) \w+ (\d+)x(\d+)/)
        return m ? m[3] + " × " + m[4] + " · " + m[1] + " " + m[2].replace("iB", "B") : ""
    }
    readonly property var colorRx: /^#([0-9a-f]{6}|[0-9a-f]{3})$/i
    // qué se muestra: todo, o solo un tipo
    property string only: ""
    readonly property var kinds: [["", "Todo"], ["text", "Texto"], ["link", "Enlaces"], ["image", "Imágenes"], ["pin", "Fijados"]]
    function norm(s) { return s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase() }

    readonly property var visibleEntries: {
        const q = norm(query.trim())
        const pinned = pins.map(p => ({ key: "fijo:" + p.v, id: "", text: p.v, full: p.t, pinned: true }))
        const rest = entries.filter(e => !pins.some(p => p.v === e.text)).map(e => ({ key: e.id, id: e.id, text: e.text, pinned: false }))
        return pinned.concat(rest)
            .filter(e => only === "" || (only === "pin" ? e.pinned : only === "text" ? ["text", "code"].includes(kindOf(e.text)) : kindOf(e.text) === only))
            .filter(e => q === "" || norm(e.text).includes(q)).slice(0, 60)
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

    onOpenChanged: if (open) { sure = false; only = ""; query = ""; search.text = ""; refresh(); search.forceActiveFocus() }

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
            // la lista baja con la selección, y por un momento el puntero quieto encima no la roba
            function walk(d) { settle.restart(); if (d > 0) list.incrementCurrentIndex(); else list.decrementCurrentIndex(); list.positionViewAtIndex(list.currentIndex, ListView.Contain) }
            Timer { id: settle; interval: 250 }
            Keys.onDownPressed: walk(1)
            Keys.onUpPressed: walk(-1)
            // Supr con el buscador vacío quita la elegida
            Keys.onDeletePressed: event => { if (text !== "" || !pop.visibleEntries.length) { event.accepted = false; return } pop.remove(pop.visibleEntries[list.currentIndex]) }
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

    // Filtros por tipo
    Row {
        spacing: Theme.space2
        visible: pop.available && (pop.entries.length > 0 || pop.pins.length > 0)
        Repeater {
            model: pop.kinds
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: pop.only === modelData[0]
                function pick() { pop.only = modelData[0]; list.currentIndex = 0; list.positionViewAtBeginning(); search.forceActiveFocus() }
                width: chipText.implicitWidth + Theme.space3 * 2; height: 28; radius: 14
                color: on ? Theme.tonalContainer : chipArea.containsMouse ? Theme.pressTint : Theme.hoverTint
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Txt { id: chipText; anchors.centerIn: parent; width: implicitWidth; text: chip.modelData[1]; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                      color: chip.on ? Theme.inkOnTonal : Theme.textSecondary }
                MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.pick() }
                KeyArea { name: "Mostrar " + chip.modelData[1]; role: Accessible.RadioButton; checked: chip.on; onActivated: chip.pick() }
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
            text: !pop.available ? "Historial no disponible" : pop.query !== "" ? "Sin coincidencias" : pop.only === "pin" ? "No hay elementos fijados" : pop.only !== "" ? "No hay elementos de este tipo" : "El portapapeles está vacío"
        }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
            wrapMode: Text.WordWrap; maximumLineCount: 2
            text: !pop.available ? "Se requiere cliphist para guardar el historial" : pop.only === "pin" ? "Fija un texto para tenerlo siempre disponible" : "Los elementos que copies aparecerán aquí"
        }
    }

    Item {
        width: parent.width
        height: Math.min(list.contentHeight, 440, pop.height - 376)     // en pantallas bajas no llega al dock
        visible: pop.visibleEntries.length > 0
        ListView {
            id: list
            anchors.fill: parent
            keyNavigationEnabled: false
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
                readonly property bool swatch: pop.colorRx.test(modelData.text.trim())
                readonly property bool chosen: list.currentIndex === index
                readonly property color ink: chosen ? Theme.inkOnTonal : Theme.textPrimary
                // alto fijo desde el comienzo: la miniatura llega tarde y las filas de abajo ya estaban colocadas
                height: row.kind === "image" ? 96 : Math.max(52, txt.implicitHeight + Theme.space3 * 2)
                radius: Theme.radiusMd
                color: chosen ? Theme.tonalContainer : Theme.hoverTint
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                border.width: 1
                border.color: "transparent"

                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered && !settle.running) list.currentIndex = row.index }
                TapHandler { onTapped: pop.copy(row.modelData) }

                Rectangle {
                    id: kindBadge
                    x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: Theme.radiusXs
                    color: row.swatch ? row.modelData.text.trim() : Theme.surfaceHigh      // un color copiado se muestra
                    border.width: 1; border.color: Theme.borderSpecular
                    Icon {
                        visible: !row.swatch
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
                    color: Theme.isDark ? Theme.sunken(0.35) : Theme.hoverTint
                }
                Image {
                    id: thumb
                    visible: row.kind === "image" && status === Image.Ready
                    anchors { left: kindBadge.right; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    height: 80; width: Math.min(168, implicitWidth * 80 / Math.max(1, implicitHeight))
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true; cache: false
                    sourceSize.height: 160
                    source: row.kind === "image" && row.modelData.id ? "file://" + pop.thumbDir + "/" + row.modelData.id + ".png" : ""
                }
                Column {
                    visible: row.kind === "image"
                    anchors { left: thumb.visible ? thumb.right : kindBadge.right; leftMargin: Theme.space3; right: actions.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    Txt { width: parent.width; text: "Imagen"; font.weight: Font.Medium; color: row.ink; elide: Text.ElideRight }
                    Txt { width: parent.width; text: pop.imageInfo(row.modelData.text); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                }
                Txt {
                    id: txt
                    visible: row.kind !== "image"
                    anchors { left: kindBadge.right; leftMargin: Theme.space3 + (row.kind === "code" ? Theme.space3 : 0); right: actions.left; rightMargin: Theme.space2 + (row.kind === "code" ? Theme.space3 : 0); verticalCenter: parent.verticalCenter }
                    text: row.modelData.text
                    textFormat: Text.PlainText
                    wrapMode: row.kind === "text" ? Text.Wrap : Text.NoWrap
                    maximumLineCount: row.kind === "text" ? 3 : 1
                    font.family: row.kind === "code" ? Theme.fontMono : Theme.fontUi
                    font.pixelSize: row.kind === "code" ? Theme.monoSize : Theme.bodySize
                    color: row.kind === "code" ? Theme.textMono : row.kind === "link" ? (row.chosen ? Theme.inkOnTonal : Theme.isDark ? Theme.accentCyan : Theme.accentSolid) : row.ink
                }

                Row {
                    id: actions
                    anchors { right: parent.right; rightMargin: Theme.space2; top: parent.top; topMargin: Theme.space2 }
                    spacing: 2
                    opacity: hover.hovered || row.modelData.pinned ? 1 : 0.75
                    IslandButton {
                        width: 28; height: 28; padding: 6
                        visible: row.kind !== "image"       // solo se fija texto
                        label: row.modelData.pinned ? "Dejar de fijar" : "Fijar"
                        onClicked: pop.togglePin(row.modelData)
                        Icon { name: "pin"; size: 14; color: row.modelData.pinned ? Theme.accentPurple : Theme.textSecondary }
                    }
                    IslandButton {
                        width: 28; height: 28; padding: 6
                        label: "Quitar"
                        onClicked: pop.remove(row.modelData)
                        Icon { name: "close"; size: 14; color: Theme.textSecondary }
                    }
                }
            }
        }
        ScrollThumb { flick: list; anchors { right: parent.right; rightMargin: -10 } }
    }

    // qué hace cada tecla
    Txt {
        width: parent.width; visible: pop.visibleEntries.length > 0
        horizontalAlignment: Text.AlignHCenter
        text: "Enter pega  ·  Mayús + Enter copia  ·  Supr elimina"
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize
    }
}
