import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Selector de widgets (Figma Frame 7): tarjeta con miniaturas; clic agrega o
// quita el widget del escritorio. Al agregar el Reloj ofrece ocultar el reloj
// de la Isla Dinámica para no tener dos.
OverlayWindow {
    id: win
    name: "widgets"

    property bool askClock: false
    onOpenChanged: if (!open) askClock = false

    function pick(id) {
        const adding = !Desk.has(id)
        Desk.toggle(id)
        if (id === "clock" && adding && !Desk.hideIslandClock) askClock = true
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        // menú sobre widgets y ventanas: vidrio más denso para que el texto de abajo no compita
        tint: Theme.menuGlass
        borderColor: Theme.menuBorder
        radius: Theme.radiusLg
        width: 700
        height: grid.y + grid.height + Theme.space6
        x: Math.min(Desk.menuAt.x + 300, win.width - width - Theme.barMargin)
        y: Math.max(win.topZone + Theme.space4, Math.min(Desk.menuAt.y, win.height - win.bottomZone - height - Theme.space4))
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        Txt { x: Theme.space6; y: Theme.space6; width: 300; text: "Widgets"; font.pixelSize: Theme.bodySize + 5; font.weight: Font.DemiBold }
        Txt {
            anchors.right: parent.right
            anchors.rightMargin: Theme.space6
            y: Theme.space6 + 4
            width: implicitWidth
            text: "Clic para agregar o quitar"
            color: Theme.textSecondary
            font.pixelSize: Theme.labelSize
        }

        Grid {
            id: grid
            x: Theme.space6; y: 64
            columns: 4
            spacing: Theme.space3
            readonly property real cw: (card.width - Theme.space6 * 2 - spacing * 3) / 4
            Repeater {
                model: Desk.catalog
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool on: Desk.has(modelData.id)
                    width: grid.cw; height: 132
                    radius: Theme.radiusMd
                    color: th.hovered ? Theme.pressTint : Theme.hoverTint
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    border.width: 1
                    border.color: on ? Qt.alpha(Theme.accentPurple, 0.7) : Theme.borderSpecular

                    // miniatura
                    Rectangle {
                        x: Theme.space2; y: Theme.space2
                        width: parent.width - Theme.space2 * 2; height: 90
                        radius: Theme.radiusXs + 2
                        color: (Theme.isDark ? Qt.rgba(0, 0, 0, 0.28) : Theme.surfaceHigh)
                        Loader {
                            anchors.centerIn: parent
                            asynchronous: true
                            sourceComponent: ({ clock: thClock, weather: thWeather, music: thMusic, perf: thPerf, calendar: thCal, notes: thNotes, pomodoro: thPomo, tasks: thTasks,
                                                battery: thIcon, games: thIcon, photo: thIcon, ribbit: thIcon })[tile.modelData.id]
                            property string glyph: tile.modelData.icon
                        }
                        Rectangle {
                            visible: tile.on
                            anchors { right: parent.right; top: parent.top; margins: 6 }
                            width: 18; height: 18; radius: 9
                            color: Theme.accentPurple
                            Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 11; color: "white" }
                        }
                    }
                    Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
                        width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; text: tile.modelData.name; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
                    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.pick(tile.modelData.id) }
                }
            }
        }
    }

    // ¿Ocultar el reloj superior?
    GlassPanel {
        visible: win.askClock
        elevated: true
        blockInput: true
        radius: Theme.radiusLg
        width: 520; height: 140
        // pegada al selector (arriba si cabe, si no abajo), nunca encima de él
        x: Math.max(Theme.space4, Math.min(win.width - width - Theme.space4, card.x + (card.width - width) / 2))
        y: card.y - win.topZone > height + Theme.space6 ? card.y - height - Theme.space3 : card.y + card.height + Theme.space3
        Rectangle {
            x: Theme.space6; y: Theme.space6
            width: 44; height: 44; radius: 12
            color: Theme.accentPurple
            Icon { anchors.centerIn: parent; themeName: "preferences-system-time-symbolic"; size: 22; color: "white" }
        }
        Column {
            x: 84; y: Theme.space6 - 2
            width: parent.width - 84 - Theme.space6
            spacing: 2
            Txt { width: parent.width; text: "¿Ocultar el reloj superior?"; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
            Txt { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                text: "Ya tienes el reloj en tu escritorio. Puedes ocultar la isla central para evitar duplicados." }
        }
        Row {
            anchors { right: parent.right; rightMargin: Theme.space6; bottom: parent.bottom; bottomMargin: Theme.space4 }
            spacing: Theme.space2
            GlassButton { text: "Mantener ambos"; onClicked: win.askClock = false }
            GlassButton { accent: true; text: "Ocultar isla"; onClicked: { Desk.setHideIslandClock(true); win.askClock = false } }
        }
    }

    // ── Miniaturas ──
    Component { id: thIcon; Icon { themeName: parent?.glyph ?? ""; size: 34; color: Theme.accentPurple; tinted: true } }
    Component { id: thClock; Column { Txt { width: implicitWidth; text: Clock.time; font.pixelSize: 26; font.weight: Font.DemiBold } Txt { width: implicitWidth; text: Clock.date; color: Theme.textSecondary; font.pixelSize: 10 } } }
    Component { id: thWeather; Row { spacing: 6; Icon { themeName: Weather.icon; size: 26 } Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Weather.temp || "19°"; font.pixelSize: 22; font.weight: Font.DemiBold } } }
    Component { id: thMusic; Row { spacing: 8
        Rectangle { width: 30; height: 30; radius: 8; color: Theme.accentPurple }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 5; Rectangle { width: 70; height: 5; radius: 2; color: Theme.textPrimary } Rectangle { width: 46; height: 5; radius: 2; color: Theme.textSecondary } } } }
    Component { id: thPerf; Column { spacing: 6; Repeater { model: [0.7, 0.45]; Rectangle { required property real modelData; width: 120; height: 6; radius: 3; color: Theme.surfaceHigh
        Rectangle { width: parent.width * modelData; height: 6; radius: 3; color: Theme.accentPurple } } } } }
    Component { id: thCal; Grid { columns: 5; spacing: 6; Repeater { model: 10; Rectangle { required property int index; width: 10; height: 10; radius: 3; color: index === 6 ? Theme.accentPurple : Theme.textSecondary; opacity: index === 6 ? 1 : 0.5 } } } }
    Component { id: thNotes; Column { spacing: 6; Repeater { model: [110, 90, 70]; Rectangle { required property int modelData; width: modelData; height: 5; radius: 2; color: Theme.textSecondary } } } }
    Component { id: thPomo; Rectangle { width: 54; height: 54; radius: 27; color: "transparent"; border.width: 4; border.color: Theme.accentPurple
        Txt { anchors.centerIn: parent; width: implicitWidth; text: "25"; font.family: Theme.fontMono; font.pixelSize: 14 } } }
    Component { id: thTasks; Column { spacing: 6; Repeater { model: 3; Row { required property int index; spacing: 6
        Rectangle { width: 10; height: 10; radius: 3; color: index === 2 ? Theme.accentPurple : "transparent"; border.width: 1; border.color: Theme.textSecondary }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 80; height: 5; radius: 2; color: Theme.textSecondary } } } } }
}
