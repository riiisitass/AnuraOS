import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Un widget de escritorio (Figma Frames 7 y 25) en su propia capa «bottom»:
// queda bajo las ventanas, se arrastra desde cualquier parte libre y guarda
// su posición en Desk. El contenido depende de `wid`.
PanelWindow {
    id: win

    required property string wid
    required property var screenRef
    screen: screenRef
    readonly property var meta: Desk.info(wid)
    readonly property var pos: Desk.widgets.find(w => w.id === wid) ?? { x: 100, y: 120 }

    WlrLayershell.namespace: "ranitax-widgets"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: wid === "tasks" || wid === "notes" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    // Mientras se arrastra, la capa ocupa toda la pantalla y la tarjeta se mueve dentro de ella.
    // Antes se movía la capa entera (margins) en cada movimiento del mouse: el compositor la
    // reubica un cuadro después y el puntero, medido contra esa ventana en movimiento, daba
    // saltos de ida y vuelta. Así el origen queda fijo y la tarjeta sigue al mouse sin temblar.
    property bool dragging: false
    property real dx: 0
    property real dy: 0
    readonly property real minY: Theme.barMargin + Theme.barHeight + Theme.space2
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    readonly property real px: Math.max(0, Math.min(sw - card.width, pos.x + dx))
    readonly property real py: Math.max(minY, Math.min(sh - card.height, pos.y + dy))
    anchors { top: true; left: true; right: dragging; bottom: dragging }
    margins.left: dragging ? 0 : px
    margins.top: dragging ? 0 : py
    color: "transparent"
    implicitWidth: meta ? meta.w : 300
    implicitHeight: meta ? meta.h : 200
    mask: Region { item: card }

    GlassPanel {
        id: card
        x: win.dragging ? win.px : 0
        y: win.dragging ? win.py : 0
        width: win.meta ? win.meta.w : 300
        height: win.meta ? win.meta.h : 200
        implicitWidth: 0; implicitHeight: 0
        radius: Theme.radiusLg
        // se levanta un poco al arrastrar
        scale: win.dragging ? 1.03 : 1
        opacity: win.dragging ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        // arrastre desde el fondo de la tarjeta (umbral de 6 px: un clic no lo mueve)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: win.dragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.OpenHandCursor : Qt.ArrowCursor)
            hoverEnabled: true
            // posición en pantalla = local + posición de la tarjeta + margen de la capa
            function g(m) { return Qt.point(m.x + card.x + win.margins.left, m.y + card.y + win.margins.top) }
            property point start
            onPressed: m => { if (m.button === Qt.LeftButton) start = g(m) }
            onPositionChanged: m => {
                if (!(m.buttons & Qt.LeftButton)) return
                const p = g(m)
                if (!win.dragging && Math.abs(p.x - start.x) + Math.abs(p.y - start.y) < 6) return
                win.dx = p.x - start.x; win.dy = p.y - start.y
                win.dragging = true
                Desk.drag = { id: win.wid, x: win.px, y: win.py, w: card.width, h: card.height }
            }
            onReleased: {
                if (win.dragging) {
                    let p = Prefs.snapGrid ? Desk.snap(win.px, win.py) : Qt.point(win.px, win.py)
                    p = Desk.freeSpot(win.wid, p.x, p.y, card.width, card.height, win.sw, win.sh)
                    Desk.move(win.wid, p.x, p.y)
                }
                win.dx = 0; win.dy = 0
                win.dragging = false
                Desk.drag = null
            }
            onCanceled: { win.dx = 0; win.dy = 0; win.dragging = false; Desk.drag = null }
            onClicked: m => { if (m.button === Qt.RightButton) { wmenu.at = Qt.point(m.x, m.y); wmenu.visible = true } }
        }

        Loader {
            anchors.fill: parent
            anchors.margins: Theme.space6
            sourceComponent: ({ clock: clockW, weather: weatherW, music: musicW, perf: perfW, calendar: calW,
                                notes: notesW, pomodoro: pomoW, tasks: tasksW })[win.wid] ?? null
        }
    }

    // ── Reloj ──
    Component {
        id: clockW
        Column {
            spacing: 2
            Txt { width: parent.width; text: Clock.time; font.pixelSize: 64; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            Txt { width: parent.width; text: Clock.longDate; font.pixelSize: Theme.bodySize + 3; font.weight: Font.Medium }
            Txt {
                width: parent.width
                text: Weather.temp !== "" ? Weather.temp + " · " + Weather.desc : ""
                color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                Component.onCompleted: Weather.refresh()
            }
        }
    }
    // ── Clima ──
    Component {
        id: weatherW
        Item {
            Component.onCompleted: Weather.refresh()
            Row {
                spacing: Theme.space3
                Icon { themeName: Weather.icon; size: 40 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Txt { width: implicitWidth; text: Weather.temp || "—"; font.pixelSize: Theme.titleSize + 10; font.weight: Font.DemiBold }
                    Txt { width: implicitWidth; text: Weather.place; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
            }
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                Txt { width: parent.width; text: Weather.desc || "Sin datos del clima"; font.weight: Font.Medium }
                Txt { width: parent.width; text: Weather.range; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
            }
        }
    }
    // ── Música ──
    Component {
        id: musicW
        Item {
            MediaCard { anchors.centerIn: parent; width: parent.width + Theme.space6 * 2 - 2; artSize: 56; color: "transparent"; border.width: 0 }
        }
    }
    // ── Rendimiento ──
    Component {
        id: perfW
        Column {
            spacing: Theme.space3
            Repeater {
                model: [
                    { t: "CPU", v: () => SystemStatus.cpu },
                    { t: "RAM", v: () => SystemStatus.ram }
                ]
                Column {
                    required property var modelData
                    width: parent.width
                    spacing: 6
                    Row {
                        width: parent.width
                        Txt { width: parent.width - pc.width; text: modelData.t; color: Theme.textSecondary; font.weight: Font.Medium }
                        Txt { id: pc; width: implicitWidth; text: Math.round(modelData.v() * 100) + " %"; font.features: { "tnum": 1 } }
                    }
                    Rectangle {
                        width: parent.width; height: 8; radius: 4; color: Theme.hoverTint
                        Rectangle {
                            width: Math.max(8, parent.width * modelData.v()); height: 8; radius: 4
                            Behavior on width { NumberAnimation { duration: Motion.ambient } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.accentPurple }
                                GradientStop { position: 1.0; color: Theme.accentCyan }
                            }
                        }
                    }
                }
            }
            Txt { width: parent.width; text: "Encendido " + SystemStatus.uptimeText(); color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }
    }
    // ── Calendario ──
    Component {
        id: calW
        Column {
            id: cal
            spacing: Theme.space2
            readonly property date now: Clock.now
            readonly property var cells: {
                const y = now.getFullYear(), m = now.getMonth()
                const first = (new Date(y, m, 1).getDay() + 6) % 7
                const days = new Date(y, m + 1, 0).getDate()
                const out = []
                for (let i = 0; i < 42; i++) { const d = i - first + 1; out.push(d >= 1 && d <= days ? d : 0) }
                return out
            }
            Txt {
                width: parent.width
                text: { const s = cal.now.toLocaleDateString(Qt.locale("es_ES"), "MMMM yyyy"); return s.charAt(0).toUpperCase() + s.slice(1) }
                font.weight: Font.DemiBold
            }
            Grid {
                id: g
                columns: 7
                width: parent.width
                readonly property real cw: width / 7
                Repeater {
                    model: ["L", "M", "X", "J", "V", "S", "D"]
                    Txt { required property string modelData; width: g.cw; height: 24; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
                Repeater {
                    model: cal.cells
                    Item {
                        required property int modelData
                        width: g.cw; height: 30
                        Rectangle {
                            anchors.centerIn: parent; width: 26; height: 26; radius: 13
                            visible: modelData === cal.now.getDate()
                            color: Theme.accentPurple
                        }
                        Txt {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: modelData > 0 ? modelData : ""
                            font.pixelSize: Theme.labelSize + 1
                            color: modelData === cal.now.getDate() ? "white" : Theme.textPrimary
                        }
                    }
                }
            }
        }
    }
    // ── Notas ──
    Component {
        id: notesW
        Column {
            spacing: Theme.space2
            Row {
                width: parent.width
                Txt { width: parent.width - 12; text: "Nota"; font.weight: Font.DemiBold }
                Rectangle { width: 10; height: 10; radius: 5; color: Theme.warning; anchors.verticalCenter: parent.verticalCenter }
            }
            TextEdit {
                width: parent.width
                height: 150
                text: Desk.notes
                wrapMode: TextEdit.Wrap
                color: Theme.textPrimary
                selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
                font.family: Theme.fontUi
                font.pixelSize: Theme.bodySize
                onTextChanged: if (text !== Desk.notes) Desk.setNotes(text)
                Txt { anchors.fill: parent; visible: parent.text === "" && !parent.activeFocus; text: "Escribe una nota…"; color: Theme.textSecondary }
            }
        }
    }
    // ── Pomodoro (Frame 25) ──
    Component {
        id: pomoW
        Column {
            spacing: Theme.space4
            Txt { width: parent.width; text: "Pomodoro"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
            Rectangle {
                width: modes.implicitWidth + 6; height: 30; radius: 15
                color: Theme.hoverTint
                border.width: 1; border.color: Theme.borderSpecular
                Row {
                    id: modes
                    anchors.centerIn: parent
                    Repeater {
                        model: ["Enfoque", "Descanso"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool on: Focus.onBreak === (index === 1)
                            width: ml.implicitWidth + Theme.space4 * 2; height: 24; radius: 12
                            color: on ? Theme.accentPurple : "transparent"
                            Txt { id: ml; anchors.centerIn: parent; width: implicitWidth; text: modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium; color: parent.on ? "white" : Theme.textSecondary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Focus.setMode(index === 1) }
                        }
                    }
                }
            }
            Item {
                width: parent.width; height: 150
                Canvas {
                    id: pr
                    anchors.centerIn: parent
                    width: 150; height: 150
                    property real p: Focus.progress
                    onPChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset()
                        const c = width / 2, r = c - 6
                        ctx.lineWidth = 8; ctx.lineCap = "round"
                        ctx.strokeStyle = Theme.hoverTint
                        ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke()
                        const g = ctx.createLinearGradient(0, 0, width, height)
                        g.addColorStop(0, Theme.accentPurple); g.addColorStop(1, Theme.accentCyan)
                        ctx.strokeStyle = g
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.001, 1 - p)); ctx.stroke()
                    }
                }
                Column {
                    anchors.centerIn: parent
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Focus.text; font.family: Theme.fontMono; font.pixelSize: 34 }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Sesión " + Focus.session + " de 4"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.space3
                GlassButton { accent: true; width: 150; themeIcon: Focus.running ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; text: Focus.running ? "Pausar" : "Iniciar"; onClicked: Focus.toggle() }
                GlassButton { themeIcon: "view-refresh-symbolic"; onClicked: Focus.reset() }
            }
        }
    }
    // ── Tareas (Frame 25) ──
    Component {
        id: tasksW
        Item {
            Column {
                id: head
                width: parent.width
                Txt { width: parent.width; text: "Tareas"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: Desk.tasks.filter(t => !t.done).length + " pendientes"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
            }
            ListView {
                anchors { top: head.bottom; topMargin: Theme.space3; bottom: input.top; bottomMargin: Theme.space3 }
                width: parent.width
                clip: true
                spacing: Theme.space2
                model: Desk.tasks
                delegate: Rectangle {
                    id: tk
                    required property var modelData
                    required property int index
                    width: ListView.view.width; height: 40
                    radius: Theme.radiusXs + 2
                    color: Theme.hoverTint
                    border.width: 1; border.color: Theme.borderSpecular
                    Rectangle {
                        id: box
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18; radius: 5
                        color: tk.modelData.done ? Theme.accentPurple : "transparent"
                        border.width: tk.modelData.done ? 0 : 1.5
                        border.color: Theme.textSecondary
                        Icon { anchors.centerIn: parent; visible: tk.modelData.done; themeName: "object-select-symbolic"; size: 12; color: "white" }
                    }
                    Txt {
                        anchors { left: box.right; leftMargin: Theme.space3; right: del.left; verticalCenter: parent.verticalCenter }
                        text: tk.modelData.text
                        font.strikeout: tk.modelData.done
                        color: tk.modelData.done ? Theme.textSecondary : Theme.textPrimary
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Desk.toggleTask(tk.index) }
                    IslandButton { id: del; width: 28; height: 28; padding: 7; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        onClicked: Desk.removeTask(tk.index); Icon { name: "close"; size: 12; color: Theme.textSecondary } }
                }
            }
            Rectangle {
                id: input
                anchors.bottom: parent.bottom
                width: parent.width; height: 40
                radius: Theme.radiusXs + 2
                color: Theme.hoverTint
                border.width: 1; border.color: ti.activeFocus ? Qt.alpha(Theme.accentPurple, 0.6) : Theme.borderSpecular
                Txt { id: plus; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: "+"; color: Theme.accentPurple; font.pixelSize: Theme.bodySize + 4 }
                TextInput {
                    id: ti
                    anchors { left: plus.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                    color: Theme.textPrimary
                    font.family: Theme.fontUi; font.pixelSize: Theme.bodySize
                    clip: true
                    onAccepted: { Desk.addTask(text); text = "" }
                    Txt { anchors.fill: parent; visible: ti.text === ""; text: "Escribe una tarea, Enter"; color: Theme.textSecondary }
                }
            }
        }
    }

    // clic derecho: menú del widget (antes lo quitaba sin preguntar)
    PopupWindow {
        id: wmenu
        property point at: Qt.point(0, 0)
        anchor.window: win
        grabFocus: true          // un clic afuera o Esc lo cierran
        anchor.rect.x: at.x
        anchor.rect.y: at.y
        implicitWidth: 220
        implicitHeight: 38 + Theme.space2 * 2
        color: "transparent"
        GlassPanel {
            anchors.fill: parent
            elevated: true
            tint: Qt.alpha(Theme.glassBase, 0.92)
            radius: Theme.radiusLg
            Rectangle {
                x: Theme.space2; y: Theme.space2; width: parent.width - Theme.space4; height: 38; radius: Theme.radiusMd
                color: qh.hovered ? Theme.hoverTint : "transparent"
                Row {
                    x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.space3
                    Icon { anchors.verticalCenter: parent.verticalCenter; themeName: "list-remove-symbolic"; size: 16; color: Theme.error }
                    Txt { anchors.verticalCenter: parent.verticalCenter; width: 160; text: "Quitar del escritorio"; color: Theme.error; elide: Text.ElideRight }
                }
                HoverHandler { id: qh }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { wmenu.visible = false; Desk.toggle(win.wid) } }
            }
        }
    }
}
