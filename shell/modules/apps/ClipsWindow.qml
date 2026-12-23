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
    property bool sure: false         // el primer toque en Eliminar avisa; el segundo lo manda a la papelera
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState

    function show(f) { wanted = f || ""; cur = null; open(); reload() }
    function reload() { if (!lister.running) { lister.got = []; lister.running = true } }
    function pick(v) {
        cur = v; a = 0; b = v.d; sure = false
        player.source = Paths.url(v.f)
        player.play()
    }
    function back() { player.stop(); player.source = ""; cur = null }
    function toggle() { if (playing) player.pause(); else { if (player.position >= b * 1000 - 60 || player.position < a * 1000) player.position = a * 1000; player.play() } }
    function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
    function size(x) { return x >= 1e9 ? (x / 1e9).toFixed(1).replace(".", ",") + " GB" : x >= 1e6 ? Math.round(x / 1e6) + " MB" : Math.max(1, Math.round(x / 1e3)) + " KB" }
    function when(t) {
        const d = new Date(t * 1000), n = new Date(), day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime()
        const k = Math.round((day(n) - day(d)) / 864e5), h = d.toLocaleTimeString(Qt.locale("es_ES"), "HH:mm")
        return k === 0 ? "Hoy, " + h : k === 1 ? "Ayer, " + h : d.toLocaleDateString(Qt.locale("es_ES"), "d MMM yyyy")
    }
    onVisibleChanged: { Clips.watched = visible; if (!visible) back() }
    Component.onDestruction: Clips.watched = false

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
        audioOutput: AudioOutput {}
        videoOutput: screen
        // repite solo el tramo elegido
        onPositionChanged: at => { if (win.cur && win.playing && at >= win.b * 1000) player.position = win.a * 1000 }
        onMediaStatusChanged: st => { if (st === MediaPlayer.EndOfMedia && win.cur) { player.position = win.a * 1000; player.play() } }
    }
    Shortcut { sequence: "Escape"; onActivated: win.cur ? win.back() : win.visible = false }
    Shortcut { sequence: "Space"; enabled: !!win.cur; onActivated: win.toggle() }
    Shortcut { sequence: "I"; enabled: !!win.cur; onActivated: win.a = Math.min(player.position / 1000, win.b - 0.5) }
    Shortcut { sequence: "O"; enabled: !!win.cur; onActivated: win.b = Math.max(player.position / 1000, win.a + 0.5) }

    // ── Galería ──
    GridView {
        id: grid
        visible: !win.cur && win.list.length > 0
        anchors { fill: parent; leftMargin: Theme.space6; rightMargin: Theme.space6 - Theme.space3; bottomMargin: Theme.space4 }
        readonly property int cols: Math.max(2, Math.floor(width / 290))
        cellWidth: Math.floor(width / cols); cellHeight: Math.round((cellWidth - Theme.space3) * 9 / 16) + 60
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: win.list
        delegate: Item {
            id: cell
            required property var modelData
            width: grid.cellWidth; height: grid.cellHeight
            ClippingRectangle {
                id: shot
                width: parent.width - Theme.space3; height: Math.round(width * 9 / 16)
                radius: Theme.radiusMd
                color: Theme.cardFill
                Image { anchors.fill: parent; source: Paths.url(cell.modelData.img); fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
                Rectangle { anchors.fill: parent; color: "black"; opacity: over.containsMouse ? 0.28 : 0; Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 30; color: "white"; opacity: over.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Motion.fast } } }
                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: Theme.space2 }
                    width: len.implicitWidth + 14; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.62)
                    Txt { id: len; anchors.centerIn: parent; width: implicitWidth; text: win.clock(cell.modelData.d); color: "white"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
                }
            }
            Txt { anchors { top: shot.bottom; topMargin: 6 } width: shot.width; text: win.when(cell.modelData.t); font.weight: Font.DemiBold }
            Txt { anchors { top: shot.bottom; topMargin: 26 } width: shot.width; text: cell.modelData.tipo + " · " + win.size(cell.modelData.b); color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            MouseArea { id: over; anchors.fill: shot; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.pick(cell.modelData) }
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

        ClippingRectangle {
            id: stage
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            height: parent.height - 156; width: Math.min(parent.width, height * 16 / 9)
            radius: Theme.radiusMd; color: "black"
            VideoOutput { id: screen; anchors.fill: parent }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.toggle() }
            Rectangle {
                visible: !win.playing
                anchors.centerIn: parent; width: 64; height: 64; radius: 32; color: Qt.rgba(0, 0, 0, 0.55)
                Icon { anchors.centerIn: parent; themeName: "media-playback-start-symbolic"; size: 26; color: "white" }
            }
        }

        // línea de tiempo: el tramo entre las dos asas es lo que se guarda
        Item {
            id: line
            anchors { top: stage.bottom; topMargin: Theme.space4; left: parent.left; right: parent.right }
            height: 40
            readonly property real dur: win.cur ? win.cur.d : 1
            function px(s) { return 12 + (width - 24) * s / dur }
            function sec(x) { return Math.max(0, Math.min(dur, (x - 12) / (width - 24) * dur)) }
            Rectangle { x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter; height: 28; radius: 8; color: Theme.hoverTint }
            Rectangle {
                x: line.px(win.a); width: Math.max(2, line.px(win.b) - x); anchors.verticalCenter: parent.verticalCenter; height: 28
                color: Qt.alpha(Theme.accentPurple, 0.32)
            }
            MouseArea { anchors.fill: parent; onPressed: m => player.position = line.sec(m.x) * 1000; onPositionChanged: m => { if (pressed) player.position = line.sec(m.x) * 1000 } }
            Rectangle { x: line.px(player.position / 1000) - 1; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 34; radius: 1; color: Theme.textPrimary }
            component Grip: Rectangle {
                id: grip
                property real at
                signal moved(real s)
                x: line.px(at) - width / 2; anchors.verticalCenter: parent.verticalCenter
                width: 12; height: 36; radius: 6
                color: Theme.accentSolid
                Rectangle { anchors.centerIn: parent; width: 2; height: 14; radius: 1; color: "white" }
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
            Txt { anchors.right: parent.right; width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: "I y O marcan inicio y fin · Espacio pausa"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }
        Row {
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: Theme.space2
            GlassButton { themeIcon: "go-previous-symbolic"; text: "Todos"; onClicked: win.back() }
            GlassButton {
                danger: win.sure; themeIcon: "user-trash-symbolic"; text: win.sure ? "¿Seguro? A la papelera" : "Eliminar"
                onClicked: {
                    if (!win.sure) { win.sure = true; calm.restart(); return }
                    const f = win.cur.f; win.back()
                    Notifs.run(["gio", "trash", f], ["En la papelera", f.split("/").pop(), "user-trash-symbolic"], ["No se pudo eliminar", f.split("/").pop()], () => win.reload())
                }
            }
            Timer { id: calm; interval: 4000; onTriggered: win.sure = false }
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
