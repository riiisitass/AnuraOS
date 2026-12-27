import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Clips: tus repeticiones (Alt+F10) y grabaciones en una galería; al abrir una se elige el tramo y se guarda
// sin perder calidad, se achica para Discord o se pasa al celular por QR. Abrir: qs … ipc call app clips [video]
AppWindow {
    id: win
    heading: "Clips"
    implicitWidth: Math.min(1240, (scr?.width ?? 1920) - 240)

    property var list: []
    property bool loaded: false
    property var cur: null            // el video abierto; null = galería
    property string wanted: ""        // el que pidió el aviso de «Clip guardado»
    property real a: 0                // tramo elegido, en segundos
    property real b: 0
    property string only: ""          // "" · Clip · Grabación
    property string strip: ""         // los diez cuadros de la línea de tiempo
    readonly property var shown: only ? list.filter(v => v.tipo === only) : list
    readonly property bool mixed: list.some(v => v.tipo === "Clip") && list.some(v => v.tipo !== "Clip")
    onMixedChanged: if (!mixed) only = ""
    property real speed: 1
    property bool mute: false
    readonly property bool keys: !!cur && !nameField.activeFocus      // escribiendo un nombre, las letras son letras
    // el nombre que le puso la persona; los automáticos son la fecha, y esa ya se muestra mejor escrita
    function own(v) { return !v || /^(grabaci[oó]n|clip|repetici[oó]n|replay|video)?[ _-]*\d{4}-\d\d-\d\d/i.test(v.n) ? "" : v.n }
    function label(v) { return own(v) || when(v.t) }
    function step(n) { const i = shown.findIndex(v => v.f === cur?.f); if (i >= 0 && shown[i + n]) pick(shown[i + n]) }
    function place() { return shown.findIndex(v => v.f === cur?.f) }
    // a la papelera de una vez, con Deshacer: más rápido que confirmar y nada se pierde
    function remove(v) {
        const f = v.f
        if (cur) back()
        list = list.filter(x => x.f !== f)
        Notifs.run(["gio", "trash", f], null, ["No se pudo eliminar", f.split("/").pop()], ok => {
            if (ok) Notifs.toast("En la papelera", f.split("/").pop(), "user-trash-symbolic", { actions: [{ t: "Deshacer", a: () => Notifs.run(["anura-clips", "restaurar", f], null, ["No se pudo recuperar", "Búscalo en la papelera"], () => win.reload()) }] })
            else win.reload()
        })
    }
    Process {
        id: namer
        property string file: ""
        stdout: SplitParser {
            onRead: l => {
                if (l.startsWith("error ")) { Notifs.toast("No se cambió el nombre", l.slice(6), "dialog-warning-symbolic"); return }
                if (!l.startsWith("ok ")) return
                const f = l.slice(3), n = f.split("/").pop().replace(/\.[^.]+$/, "")
                const swap = v => v.f === namer.file ? Object.assign({}, v, { f: f, n: n }) : v
                // el reproductor ya tiene el archivo abierto: sigue sin cortarse
                win.list = win.list.map(swap); if (win.cur) win.cur = swap(win.cur)
            }
        }
        onExited: nameField.text = win.own(win.cur)
    }
    function rename(t) {
        t = t.trim()
        if (!cur || !t || t === own(cur) || namer.running) { nameField.text = own(cur); return }
        namer.file = cur.f; namer.command = ["anura-clips", "nombrar", cur.f, t]; namer.running = true
    }
    // los diez cuadros de la tarjeta que tiene el puntero encima
    property string peekFile: ""
    property string peekStrip: ""
    function peek(f) { peekFile = f; peekStrip = ""; if (f) peekWait.restart(); else peekWait.stop() }
    Timer { id: peekWait; interval: 220; onTriggered: { peeker.running = false; peeker.file = win.peekFile; peeker.command = ["anura-clips", "tira", win.peekFile]; peeker.running = true } }
    Process {
        id: peeker
        property string file: ""
        stdout: SplitParser { onRead: l => { if (peeker.file === win.peekFile) win.peekStrip = Paths.url(l) } }
    }
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState

    function show(f) { wanted = f || ""; cur = null; open(); reload() }
    function reload() { if (!lister.running) { lister.got = []; lister.running = true } }
    function pick(v) {
        cur = v; a = 0; b = v.d; strip = ""; speed = 1; nameField.text = own(v); peek("")
        stripper.running = false; stripper.command = ["anura-clips", "tira", v.f]; stripper.running = true
        player.source = Paths.url(v.f)
        player.play()
    }
    function back() { player.stop(); player.source = ""; cur = null }
    function toggle() { if (playing) player.pause(); else { if (player.position >= b * 1000 - 60 || player.position < a * 1000) player.position = a * 1000; player.play() } }
    function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
    function size(x) { return x >= 1e9 ? (x / 1e9).toFixed(1).replace(".", ",") + " GB" : x >= 1e6 ? Math.round(x / 1e6) + " MB" : Math.max(1, Math.round(x / 1e3)) + " kB" }
    function when(t) {
        const d = new Date(t * 1000), n = new Date(), day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime()
        const k = Math.round((day(n) - day(d)) / 864e5), h = d.toLocaleTimeString(Qt.locale("es_ES"), "HH:mm")
        return k === 0 ? "Hoy, " + h : k === 1 ? "Ayer, " + h : d.toLocaleDateString(Qt.locale("es_ES"), "d MMM yyyy")
    }
    onVisibleChanged: { Clips.watched = visible; if (!visible) { back(); peek("") } }
    Component.onDestruction: Clips.watched = false

    function nudge(s) { player.position = Math.max(a, Math.min(b - 0.05, player.position / 1000 + s)) * 1000 }
    Process {
        id: stripper
        stdout: SplitParser { onRead: l => { if (win.cur && stripper.command[2] === win.cur.f) win.strip = Paths.url(l) } }
    }
    Process {
        id: lister
        property var got: []
        command: ["anura-clips", "lista"]
        stdout: SplitParser {
            onRead: l => {
                try { lister.got.push(JSON.parse(l)) } catch (e) { return }
                // la primera vez las miniaturas tardan: van apareciendo
                if (!win.loaded) win.list = lister.got.slice()
                const v = lister.got[lister.got.length - 1]
                if (win.wanted && v.f === win.wanted) { win.wanted = ""; win.pick(v) }
            }
        }
        onExited: { win.list = lister.got.slice(); win.loaded = true; win.wanted = "" }
    }
    Connections {
        target: Clips
        function onSaved(f) {
            if (!win.visible) return
            Notifs.toast("Guardado", f.split("/").pop(), "media-record-symbolic", { actions: [{ t: "Mostrar en la carpeta", a: () => Clips.reveal(f) }] })
            win.reload()
        }
        function onFailed(why) { if (win.visible) Notifs.toast("No se guardó el video", why, "dialog-warning-symbolic") }
    }
    MediaPlayer {
        id: player
        audioOutput: AudioOutput { muted: win.mute }
        playbackRate: win.speed
        videoOutput: screen
        // repite solo el tramo elegido
        onPositionChanged: at => { if (win.cur && win.playing && at >= win.b * 1000) player.position = win.a * 1000 }
        onMediaStatusChanged: st => { if (st === MediaPlayer.EndOfMedia && win.cur) { player.position = win.a * 1000; player.play() } }
    }
    Shortcut { sequence: "Escape"; onActivated: win.cur ? win.back() : win.visible = false }
    Shortcut { sequence: "Space"; enabled: win.keys; onActivated: win.toggle() }
    Shortcut { sequence: "I"; enabled: win.keys; onActivated: win.a = Math.min(player.position / 1000, win.b - 0.5) }
    Shortcut { sequence: "O"; enabled: win.keys; onActivated: win.b = Math.max(player.position / 1000, win.a + 0.5) }

    Shortcut { sequence: "Left"; enabled: win.keys; onActivated: win.nudge(-1) }
    Shortcut { sequence: "Right"; enabled: win.keys; onActivated: win.nudge(1) }
    Shortcut { sequence: "M"; enabled: win.keys; onActivated: win.mute = !win.mute }
    Shortcut { sequence: "PgUp"; enabled: win.keys; onActivated: win.step(-1) }
    Shortcut { sequence: "PgDown"; enabled: win.keys; onActivated: win.step(1) }

    // botón redondo sobre el video: oscuro también de día
    component RoundTool: Rectangle {
        id: rt
        property string icon: ""
        property string text: ""
        property string name: ""
        signal picked()
        width: text ? Math.max(34, rtx.implicitWidth + 20) : 34; height: 34; radius: 17
        color: Qt.rgba(0, 0, 0, rtT.pressed ? 0.85 : rtH.hovered ? 0.75 : 0.58)
        Icon { visible: !rt.text; anchors.centerIn: parent; themeName: rt.icon; size: 16; tinted: true; color: "white" }
        Txt { id: rtx; visible: !!rt.text; anchors.centerIn: parent; width: implicitWidth; text: rt.text; color: "white"; font.weight: Font.DemiBold; font.pixelSize: Theme.labelSize + 1 }
        HoverHandler { id: rtH; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: rtT; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: rt.picked() }
        KeyArea { name: rt.name; radius: rt.radius; onActivated: rt.picked() }
    }

    // ── Galería ──
    Item {
        id: head
        visible: grid.visible
        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: Theme.space6; rightMargin: Theme.space6 }
        height: 48
        Row {
            visible: win.mixed
            spacing: Theme.space2
            Repeater {
                model: [["", "Todo"], ["Clip", "Clips"], ["Grabación", "Grabaciones"]]
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool on: win.only === modelData[0]
                    function pick() { win.only = modelData[0]; grid.positionViewAtBeginning() }
                    width: chipText.implicitWidth + Theme.space3 * 2; height: 28; radius: 14
                    color: on ? Theme.tonalContainer : chipArea.containsMouse ? Theme.pressTint : Theme.hoverTint
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    readonly property int n: modelData[0] ? win.list.filter(v => v.tipo === modelData[0]).length : win.list.length
                    Txt { id: chipText; anchors.centerIn: parent; width: implicitWidth; text: chip.modelData[1] + "  " + chip.n; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                          color: chip.on ? Theme.inkOnTonal : Theme.textSecondary }
                    MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.pick() }
                    KeyArea { name: "Mostrar " + chip.modelData[1]; role: Accessible.RadioButton; checked: chip.on; onActivated: chip.pick() }
                }
            }
        }
        Txt {
            anchors { left: win.mixed ? undefined : parent.left; right: win.mixed ? tools.left : undefined; rightMargin: Theme.space4 }
            height: 32; verticalAlignment: Text.AlignVCenter; width: implicitWidth
            color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
            text: (win.shown.length === 1 ? "1 video" : win.shown.length + " videos") + " · " + win.size(win.shown.reduce((s, v) => s + v.b, 0)) + " en total"
        }
        Row {
            id: tools
            anchors.right: parent.right; spacing: Theme.space2
            GlassButton { height: 32; themeIcon: "document-open-recent-symbolic"; accent: Prefs.replay; text: Prefs.replay ? "Alt + F10 guarda 30 s" : "Activar repetición"; onClicked: Prefs.set("replay", !Prefs.replay) }
            GlassButton { height: 32; themeIcon: SystemStatus.recording ? "media-playback-stop-symbolic" : "media-record-symbolic"; text: SystemStatus.recording ? "Detener" : "Grabar"; onClicked: SystemStatus.toggleRecord() }
        }
        // una grabación recién terminada aparece sola
        Connections { target: SystemStatus; function onRecordingChanged() { if (!SystemStatus.recording && win.visible) fresh.restart() } }
        Timer { id: fresh; interval: 1500; onTriggered: win.reload() }
    }
    ScrollThumb { flick: grid; anchors { right: parent.right; rightMargin: 6 } }
    GridView {
        id: grid
        visible: !win.cur && win.list.length > 0
        anchors { fill: parent; topMargin: head.height; leftMargin: Theme.space6; rightMargin: Theme.space6 - Theme.space3; bottomMargin: Theme.space4 }
        readonly property int cols: Math.max(2, Math.min(win.shown.length <= 6 ? 3 : 99, Math.floor(width / 290)))      // con pocos, más grandes
        cellWidth: Math.floor(width / cols); cellHeight: Math.round((cellWidth - Theme.space3) * 9 / 16) + 60
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: win.shown
        delegate: Item {
            id: cell
            required property var modelData
            readonly property bool hot: win.peekFile === modelData.f && win.peekStrip !== ""
            readonly property bool near: cellHover.hovered
            width: grid.cellWidth; height: grid.cellHeight
            HoverHandler { id: cellHover; onHoveredChanged: if (hovered) win.peek(cell.modelData.f); else if (win.peekFile === cell.modelData.f) win.peek("") }
            ClippingRectangle {
                id: shot
                width: parent.width - Theme.space3; height: Math.round(width * 9 / 16)
                radius: Theme.radiusMd
                color: Theme.cardFill
                Image { anchors.fill: parent; source: Paths.url(cell.modelData.img); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
                // al mover el puntero de lado a lado se recorre el video
                Image {
                    readonly property int k: Math.max(0, Math.min(9, Math.floor(over.mouseX / Math.max(1, shot.width) * 10)))
                    visible: cell.hot && status === Image.Ready
                    source: cell.hot ? win.peekStrip : ""; asynchronous: true
                    width: shot.width * 10; height: shot.height; x: -k * shot.width
                }
                Rectangle { anchors.fill: parent; color: "black"; opacity: cell.near && !cell.hot ? 0.28 : 0; Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 30; color: "white"; opacity: cell.near && !cell.hot ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space2 }
                    width: len.implicitWidth + 14; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.62)
                    Txt { id: len; anchors.centerIn: parent; width: implicitWidth; text: win.clock(cell.modelData.d); color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                }
                Rectangle { visible: cell.hot; anchors.bottom: parent.bottom; height: 3; color: Theme.accentSolid; width: parent.width * Math.max(0, Math.min(1, over.mouseX / Math.max(1, shot.width))) }
            }
            Txt { anchors { top: shot.bottom; topMargin: 6 } width: shot.width; text: win.label(cell.modelData); elide: Text.ElideRight; font.weight: Font.DemiBold }
            Txt { anchors { top: shot.bottom; topMargin: 26 } width: shot.width; text: (win.own(cell.modelData) ? win.when(cell.modelData.t) : cell.modelData.tipo) + " · " + Math.min(cell.modelData.w, cell.modelData.h) + "p · " + win.size(cell.modelData.b); color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            MouseArea { id: over; anchors.fill: shot; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.pick(cell.modelData) }
            KeyArea { anchors.fill: shot; name: "Abrir " + cell.modelData.tipo + ", " + win.label(cell.modelData); onActivated: win.pick(cell.modelData) }
            // lo más usado, sin abrirlo
            Row {
                anchors { top: shot.top; right: shot.right; margins: Theme.space2 }
                spacing: 6
                opacity: cell.near ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                Repeater {
                    model: [["phone-symbolic", "Pasar al celular", () => Overlays.share(cell.modelData.f)], ["folder-symbolic", "Mostrar en la carpeta", () => Clips.reveal(cell.modelData.f)], ["user-trash-symbolic", "Eliminar", () => win.remove(cell.modelData)]]
                    RoundTool { required property var modelData; icon: modelData[0]; name: modelData[1]; onPicked: modelData[2]() }
                }
            }
        }
    }

    // ── Sin videos ──
    Column {
        visible: !win.cur && win.loaded && win.list.length === 0
        anchors.centerIn: parent
        width: 460; spacing: Theme.space3
        Icon { anchors.horizontalCenter: parent.horizontalCenter; themeName: "media-record-symbolic"; size: 40; opacity: 0.55 }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Todavía no hay clips"; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
        Txt {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; color: Theme.textSecondary
            text: Prefs.replay ? "Pulsa Alt + F10 cuando pase algo bueno: se guardan los últimos 30 segundos."
                               : "Con la repetición instantánea, Alt + F10 guarda los últimos 30 segundos de lo que jugabas."
        }
        GlassButton { visible: !Prefs.replay; anchors.horizontalCenter: parent.horizontalCenter; primary: true; text: "Activar repetición"; onClicked: Prefs.set("replay", true) }
    }

    // ── Un video: verlo, elegir el tramo y sacarlo ──
    Item {
        visible: !!win.cur
        anchors { fill: parent; leftMargin: Theme.space6; rightMargin: Theme.space6; bottomMargin: Theme.space6 }

        // nombre (se cambia ahí mismo), datos y el video anterior o siguiente
        Item {
            id: titleRow
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 36
            Rectangle {
                id: nameBox
                width: Math.min(420, parent.width * 0.42); height: 34; radius: 10
                color: nameField.activeFocus ? Theme.surfaceHighest : nameHover.hovered ? Theme.hoverTint : "transparent"
                border.width: 1; border.color: nameField.activeFocus ? Theme.accentSolid : "transparent"
                HoverHandler { id: nameHover; cursorShape: Qt.IBeamCursor }
                TextInput {
                    id: nameField
                    anchors { fill: parent; leftMargin: Theme.space3; rightMargin: 34 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 100
                    font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 2; font.weight: Font.DemiBold
                    color: Theme.textPrimary; selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                    Accessible.name: "Nombre del video"
                    onAccepted: { win.rename(text); focus = false }
                    onActiveFocusChanged: if (activeFocus) selectAll()
                    Keys.onEscapePressed: { text = win.own(win.cur); focus = false }
                    Txt { visible: !nameField.text; anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: nameField.activeFocus ? "Escribe un nombre" : "Ponle un nombre"; color: Theme.textSecondary }
                }
                Icon { anchors { right: parent.right; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter } themeName: "document-edit-symbolic"; size: 15; opacity: 0.6 }
            }
            Txt {
                anchors { left: nameBox.right; leftMargin: Theme.space3; right: pager.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                text: win.cur ? win.when(win.cur.t) + " · " + Math.min(win.cur.w, win.cur.h) + "p · " + win.size(win.cur.b) : ""; color: Theme.textSecondary; elide: Text.ElideRight
            }
            Row {
                id: pager
                visible: win.shown.length > 1
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space1
                readonly property int at: { win.shown; win.cur; return win.place() }
                GlassButton { height: 32; width: height; horizontalPadding: 0; themeIcon: "go-previous-symbolic"; label: "Video anterior"; opacity: pager.at > 0 ? 1 : 0.4; onClicked: win.step(-1) }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: 58; horizontalAlignment: Text.AlignHCenter; text: (pager.at + 1) + " de " + win.shown.length; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                GlassButton { height: 32; width: height; horizontalPadding: 0; themeIcon: "go-next-symbolic"; label: "Video siguiente"; opacity: pager.at < win.shown.length - 1 ? 1 : 0.4; onClicked: win.step(1) }
            }
        }

        ClippingRectangle {
            id: stage
            anchors { top: titleRow.bottom; topMargin: Theme.space2; horizontalCenter: parent.horizontalCenter }
            height: parent.height - 176 - titleRow.height - Theme.space2; width: Math.min(parent.width, height * 16 / 9)
            radius: Theme.radiusMd; color: "black"
            VideoOutput { id: screen; anchors.fill: parent }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.toggle() }
            Rectangle {
                visible: !win.playing
                anchors.centerIn: parent; width: 64; height: 64; radius: 32; color: Qt.rgba(0, 0, 0, 0.55)
                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 26; color: "white" }
            }
            Row {
                anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space3 }
                spacing: 6
                RoundTool { readonly property var l: [1, 0.5, 0.25, 2]; text: String(win.speed).replace(".", ",") + "×"; name: "Velocidad"; onPicked: win.speed = l[(l.indexOf(win.speed) + 1) % l.length] }
                RoundTool { icon: win.mute ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"; name: win.mute ? "Activar el sonido" : "Silenciar"; onPicked: win.mute = !win.mute }
            }
        }

        // línea de tiempo: el tramo entre las dos asas es lo que se guarda
        Item {
            id: line
            anchors { top: stage.bottom; topMargin: Theme.space4; left: parent.left; right: parent.right }
            height: 60
            readonly property real dur: win.cur ? win.cur.d : 1
            function px(s) { return 12 + (width - 24) * s / dur }
            function sec(x) { return Math.max(0, Math.min(dur, (x - 12) / (width - 24) * dur)) }
            // los cuadros del video; lo que queda fuera del tramo se oscurece
            ClippingRectangle {
                x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; height: 48; radius: 8; color: Theme.hoverTint
                Image {
                    anchors.fill: parent; source: win.strip; asynchronous: true; fillMode: Image.Stretch
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
                }
                Rectangle { width: line.px(win.a) - 12; height: parent.height; color: Qt.rgba(0, 0, 0, 0.64) }
                Rectangle { x: line.px(win.b) - 12; width: parent.width - x; height: parent.height; color: Qt.rgba(0, 0, 0, 0.64) }
            }
            Rectangle {
                x: line.px(win.a); width: Math.max(2, line.px(win.b) - x); anchors.verticalCenter: parent.verticalCenter; height: 52; radius: 4
                color: "transparent"; border.width: 2; border.color: Theme.accentSolid
            }
            MouseArea { anchors.fill: parent; onPressed: m => player.position = line.sec(m.x) * 1000; onPositionChanged: m => { if (pressed) player.position = line.sec(m.x) * 1000 } }
            Rectangle { x: line.px(player.position / 1000) - 1; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 58; radius: 1.5; color: "white"; border.width: 0.5; border.color: Qt.rgba(0, 0, 0, 0.6) }
            component Grip: Rectangle {
                id: grip
                property real at
                signal moved(real s)
                x: line.px(at) - width / 2; anchors.verticalCenter: parent.verticalCenter
                width: 14; height: 56; radius: 6
                color: Theme.accentSolid
                Rectangle { anchors.centerIn: parent; width: 2; height: 18; radius: 1; color: "white" }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -8
                    cursorShape: Qt.SizeHorCursor; preventStealing: true
                    onPositionChanged: m => { if (pressed) grip.moved(line.sec(mapToItem(line, m.x, 0).x)) }
                }
            }
            Grip { at: win.a; onMoved: s => { win.a = Math.max(0, Math.min(s, win.b - 0.5)); player.position = win.a * 1000 } }
            Grip { at: win.b; onMoved: s => { win.b = Math.min(line.dur, Math.max(s, win.a + 0.5)); player.position = Math.max(win.a, win.b - 0.1) * 1000; player.pause() } }
        }
        Item {
            anchors { top: line.bottom; topMargin: 2; left: parent.left; right: parent.right }
            height: 18
            Txt { width: parent.width / 2; text: win.clock(win.a) + " – " + win.clock(win.b) + " · " + (win.b - win.a).toFixed(1).replace(".", ",") + " s elegidos"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            Txt { anchors.right: parent.right; width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: "I y O marcan inicio y fin · ← → un segundo · Espacio pausa · M silencia"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }
        Row {
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: Theme.space2
            GlassButton { themeIcon: "go-previous-symbolic"; text: "Todos"; onClicked: win.back() }
            GlassButton {
                themeIcon: "user-trash-symbolic"; text: "Eliminar"
                onClicked: win.remove(win.cur)
            }
        }
        Row {
            anchors { right: parent.right; bottom: parent.bottom }
            spacing: Theme.space2
            GlassButton { visible: Clips.busy !== ""; text: "Cancelar"; onClicked: Clips.cancel() }
            GlassButton { visible: Clips.busy === ""; themeIcon: "folder-symbolic"; text: "Carpeta"; onClicked: Clips.reveal(win.cur.f) }
            GlassButton { visible: Clips.busy === ""; themeIcon: "phone-symbolic"; text: "Al celular"; onClicked: { player.pause(); Overlays.share(win.cur.f) } }
            GlassButton { themeIcon: "document-save-symbolic"; text: Clips.busy === "discord" ? "Preparando… " + Clips.progress + " %" : "Para Discord (10 MB)"; enabled: Clips.busy === ""; onClicked: if (Clips.busy === "") Clips.start("discord", win.cur.f, win.a, win.b) }
            GlassButton {
                primary: true; themeIcon: "edit-cut-symbolic"; text: Clips.busy === "recortar" ? "Guardando…" : "Guardar recorte"
                readonly property bool can: Clips.busy === "" && !!win.cur && win.b - win.a < win.cur.d - 0.05
                opacity: can ? 1 : 0.5
                onClicked: if (can) Clips.start("recortar", win.cur.f, win.a, win.b)
            }
        }
    }
}
