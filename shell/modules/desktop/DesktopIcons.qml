import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Archivos y carpetas de ~/Escritorio como íconos, en columnas bajo la Papelera.
// Clic: selecciona (Ctrl suma). Doble clic o Enter: abre. F2: renombra.
// Supr o clic derecho › Mover a la papelera: a la papelera (gio trash).
// Arrastrar un ícono sobre la Papelera también lo manda a la papelera.
PanelWindow {
    id: win
    required property var screenRef
    screen: screenRef

    WlrLayershell.namespace: "ranitax-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    readonly property int topY: Theme.barMargin + Theme.barHeight + Theme.space6 + (Prefs.showTrash ? 96 + Theme.space2 : 0)
    margins.top: topY
    margins.left: Theme.barMargin + Theme.space4
    color: "transparent"
    visible: files.length > 0

    readonly property int cell: 104
    readonly property int rows: Math.max(1, Math.floor((screenRef.height - topY - Theme.barMargin - Theme.dockHeight - Theme.space6) / cell))
    implicitWidth: Math.max(1, Math.ceil(files.length / rows)) * 96
    implicitHeight: Math.max(1, Math.min(files.length, rows)) * cell

    property string dir: ""
    property var files: []           // [{ name, dir: bool }]
    property var sel: []
    property string renaming: ""

    function path(n) { return dir + "/" + n }
    function isSel(n) { return sel.indexOf(n) >= 0 }
    function select(n, add) {
        if (add) sel = isSel(n) ? sel.filter(x => x !== n) : sel.concat([n])
        else sel = [n]
        keys.forceActiveFocus()
    }
    function open(n) { Quickshell.execDetached(["sh", "-c", 'case "$1" in *.desktop) gio launch "$1" || xdg-open "$1";; *) xdg-open "$1";; esac', "abrir", path(n)]) }
    function trash(names) {
        if (!names.length) return
        Quickshell.execDetached(["gio", "trash", "--"].concat(names.map(path)))
        files = files.filter(f => names.indexOf(f.name) < 0)
        sel = []
        Notifs.toast("Movido a la papelera", names.length === 1 ? names[0] : names.length + " elementos", "user-trash-symbolic")
        refresh.restart()
    }
    function rename(oldN, newN) {
        renaming = ""
        newN = newN.trim().replace(/\//g, "-")
        if (!newN || newN === oldN) return
        Quickshell.execDetached(["mv", "-n", "--", path(oldN), path(newN)])
        files = files.map(f => f.name === oldN ? { name: newN, dir: f.dir } : f)
        sel = [newN]
        refresh.restart()
    }
    function iconFor(f) {
        if (f.dir) return "folder"
        const e = (f.name.split(".").pop() || "").toLowerCase()
        if (["png", "jpg", "jpeg", "webp", "gif", "svg", "bmp"].indexOf(e) >= 0) return "image-x-generic"
        if (["mp3", "ogg", "oga", "flac", "wav", "m4a", "opus"].indexOf(e) >= 0) return "audio-x-generic"
        if (["mp4", "mkv", "webm", "avi", "mov"].indexOf(e) >= 0) return "video-x-generic"
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(e) >= 0) return "package-x-generic"
        if (e === "pdf") return "application-pdf"
        if (e === "sh") return "text-x-script"
        if (e === "desktop") return "application-x-executable"
        if (["txt", "md", "log", "conf", "json"].indexOf(e) >= 0) return "text-x-generic"
        return "text-x-generic"
    }

    // lista de ~/Escritorio cada 2 s (y al instante tras crear, borrar o renombrar)
    Timer { id: refresh; interval: 300; onTriggered: lister.running = true }
    Timer { interval: 2000; repeat: true; running: true; triggeredOnStart: true; onTriggered: if (!lister.running) lister.running = true }
    Process {
        id: lister
        command: ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; mkdir -p "$d"; echo "$d"; cd "$d" && for f in *; do [ -e "$f" ] || continue; if [ -d "$f" ]; then echo "d/$f"; else echo "f/$f"; fi; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").filter(x => x)
                win.dir = l.shift() || ""
                const nf = l.map(x => ({ name: x.slice(2), dir: x[0] === "d" }))
                if (JSON.stringify(nf) !== JSON.stringify(win.files)) win.files = nf
                win.sel = win.sel.filter(n => nf.some(f => f.name === n))
                // carpeta recién creada desde el menú del escritorio: se renombra en el acto
                if (Desk.pendingRename !== "" && nf.some(f => f.name === Desk.pendingRename)) {
                    win.sel = [Desk.pendingRename]; win.renaming = Desk.pendingRename; Desk.pendingRename = ""
                }
            }
        }
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (win.renaming !== "") return
            if (e.key === Qt.Key_Delete) { win.trash(win.sel); e.accepted = true }
            else if (e.key === Qt.Key_F2 && win.sel.length === 1) { win.renaming = win.sel[0]; e.accepted = true }
            else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && win.sel.length) { win.sel.forEach(win.open); e.accepted = true }
            else if (e.key === Qt.Key_Escape) { win.sel = []; e.accepted = true }
            else if (e.key === Qt.Key_A && (e.modifiers & Qt.ControlModifier)) { win.sel = win.files.map(f => f.name); e.accepted = true }
        }
    }

    Repeater {
        model: win.files
        Item {
            id: it
            required property var modelData
            required property int index
            readonly property bool on: win.isSel(modelData.name)
            x: Math.floor(index / win.rows) * 96
            y: (index % win.rows) * win.cell
            width: 96; height: win.cell - 4

            Rectangle {
                anchors.fill: parent
                radius: 18
                color: it.on ? Qt.alpha(Theme.accentPurple, 0.28) : (hov.hovered ? Theme.hoverTint : "transparent")
                border.width: it.on || hov.hovered ? 1 : 0
                border.color: it.on ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.borderSpecular
            }
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                themeName: win.iconFor(it.modelData)
                size: 48
            }
            Txt {
                visible: win.renaming !== it.modelData.name
                x: 4; y: 60; width: parent.width - 8
                horizontalAlignment: Text.AlignHCenter
                text: it.modelData.name
                font.pixelSize: Theme.labelSize + 1
                font.weight: Font.Medium
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.45)
            }
            Rectangle {
                visible: win.renaming === it.modelData.name
                x: 2; y: 58; width: parent.width - 4; height: 24; radius: 6
                color: Qt.alpha(Theme.glassBase, 0.95)
                border.width: 1; border.color: Theme.accentPurple
                TextInput {
                    id: ed
                    anchors.fill: parent; anchors.margins: 4
                    color: Theme.textPrimary
                    font.family: Theme.fontUi; font.pixelSize: Theme.labelSize + 1
                    horizontalAlignment: TextInput.AlignHCenter
                    clip: true
                    selectByMouse: true
                    onVisibleChanged: if (visible) { text = it.modelData.name; forceActiveFocus(); const dot = text.lastIndexOf("."); select(0, it.modelData.dir || dot <= 0 ? text.length : dot) }
                    Keys.onReturnPressed: win.rename(it.modelData.name, text)
                    Keys.onEnterPressed: win.rename(it.modelData.name, text)
                    Keys.onEscapePressed: { win.renaming = ""; keys.forceActiveFocus() }
                    onActiveFocusChanged: if (!activeFocus && win.renaming === it.modelData.name) win.rename(it.modelData.name, text)
                }
            }

            HoverHandler { id: hov }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: m => {
                    if (m.button === Qt.RightButton) {
                        if (!it.on) win.select(it.modelData.name, false)
                        ctx.at = Qt.point(it.x + m.x, it.y + m.y)
                        ctx.visible = true
                    } else win.select(it.modelData.name, m.modifiers & Qt.ControlModifier)
                }
                onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.open(it.modelData.name) }
            }
        }
    }

    // menú de un ícono
    PopupWindow {
        id: ctx
        property point at: Qt.point(0, 0)
        anchor.window: win
        grabFocus: true          // un clic afuera o Esc lo cierran
        anchor.rect.x: at.x
        anchor.rect.y: at.y
        implicitWidth: 230
        implicitHeight: cm.implicitHeight + Theme.space2 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent
            elevated: true
            tint: Qt.alpha(Theme.glassBase, 0.92)
            radius: Theme.radiusLg
            Column {
                id: cm
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4
                Repeater {
                    model: [
                        { t: "Abrir", i: "document-open-symbolic", a: () => win.sel.forEach(win.open) },
                        { t: "Renombrar", i: "document-edit-symbolic", a: () => { if (win.sel.length === 1) win.renaming = win.sel[0] } },
                        { t: "Mostrar en Archivos", i: "folder-open-symbolic", a: () => Quickshell.execDetached(["thunar", win.dir]) },
                        { t: "Mover a la papelera", i: "user-trash-symbolic", a: () => win.trash(win.sel) }
                    ]
                    Rectangle {
                        required property var modelData
                        width: cm.width; height: 38; radius: Theme.radiusMd
                        color: ih.hovered ? Theme.hoverTint : "transparent"
                        Row {
                            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData.i; size: 16; color: modelData.t === "Mover a la papelera" ? Theme.error : Theme.textPrimary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: 170; text: modelData.t; elide: Text.ElideRight; color: modelData.t === "Mover a la papelera" ? Theme.error : Theme.textPrimary }
                        }
                        HoverHandler { id: ih }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { ctx.visible = false; parent.modelData.a() } }
                    }
                }
            }
        }
    }
}
