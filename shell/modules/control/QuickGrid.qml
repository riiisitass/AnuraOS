import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Mosaicos del Centro de control. En edición: arrastrar ordena, − quita y + agrega.
// Se guarda en Prefs.ccTiles (lista de ids, en orden).
Item {
    id: root
    property bool editing: false
    readonly property int gap: Theme.space2
    readonly property int th: 52
    readonly property real half: (width - gap) / 2

    readonly property var all: [
        { id: "oscuro", t: "Modo oscuro", i: Theme.isDark ? "weather-clear-night-symbolic" : "weather-clear-symbolic", on: () => Theme.isDark, a: () => ThemeFade.toggle() },
        { id: "nomolestar", t: "No molestar", i: "notifications-disabled-symbolic", on: () => Notifs.doNotDisturb, a: () => Notifs.doNotDisturb = !Notifs.doNotDisturb },
        { id: "juego", t: "Modo Juego", i: "input-gaming-symbolic", on: () => SystemStatus.gameMode, a: () => SystemStatus.setGameMode(!SystemStatus.gameMode) },
        { id: "nocturna", t: "Luz nocturna", i: "night-light-symbolic", on: () => SystemStatus.nightLight, a: () => SystemStatus.setNightLight(!SystemStatus.nightLight) },
        { id: "ahorro", t: "Ahorro de energía", i: "battery-level-30-symbolic", av: () => SystemStatus.powerProfile !== "", on: () => SystemStatus.powerProfile === "power-saver",
          a: () => SystemStatus.setPowerProfile(SystemStatus.powerProfile === "power-saver" ? "balanced" : "power-saver") },
        { id: "activo", t: "Mantener activo", i: "preferences-desktop-screensaver-symbolic", on: () => SystemStatus.caffeine, a: () => SystemStatus.setCaffeine(!SystemStatus.caffeine) },
        { id: "zen", t: "Modo Zen", i: "view-fullscreen-symbolic", on: () => Desk.zen, a: () => { Desk.zen = !Desk.zen; Overlays.close() } },
        { id: "widgets", t: "Ocultar widgets", i: "view-grid-symbolic", on: () => Desk.clean, a: () => Desk.clean = !Desk.clean },
        { id: "dock", t: "Esconder el dock", i: "go-bottom-symbolic", on: () => Prefs.dockAutoHide, a: () => Prefs.set("dockAutoHide", !Prefs.dockAutoHide) },
        { id: "ligero", t: "Modo Ligero", i: "power-profile-power-saver-symbolic", on: () => Prefs.lightMode, a: () => Prefs.set("lightMode", !Prefs.lightMode) },
        { id: "celular", t: "Conectar celular", i: "phone-symbolic", on: () => Companion.connected, a: () => Overlays.open("companion") },
        { id: "mosaico", t: "Ventanas en mosaico", i: "focus-windows-symbolic", on: () => Prefs.tiling, a: () => Prefs.set("tiling", !Prefs.tiling) }
    ]
    readonly property var on: Prefs.ccTiles.filter(id => all.some(x => x.id === id))
    readonly property var off: all.map(x => x.id).filter(id => !on.includes(id))
    readonly property real onH: Math.ceil(on.length / 2) * (th + gap) - (on.length ? gap : 0)
    height: editing && off.length ? onH + 34 + Math.ceil(off.length / 2) * (th + gap) - gap : onH
    Behavior on height { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }

    // orden provisional mientras se arrastra
    property var order: on
    property string dragId: ""
    onOnChanged: if (dragId === "") order = on
    onEditingChanged: { dragId = ""; order = on }

    Repeater {
        model: root.all
        Item {
            id: cell
            required property var modelData
            readonly property string tid: modelData.id
            readonly property int pos: root.order.indexOf(tid)
            readonly property int offPos: root.off.indexOf(tid)
            readonly property bool used: pos >= 0
            readonly property bool held: root.dragId === tid
            readonly property int slot: used ? pos : offPos
            readonly property real homeX: (slot % 2) * (root.half + root.gap)
            readonly property real homeY: Math.floor(slot / 2) * (root.th + root.gap) + (used ? 0 : root.onH + 34)
            property real dragX: 0
            property real dragY: 0
            visible: used || root.editing
            width: root.half; height: root.th
            z: held ? 2 : 0
            x: held ? dragX : homeX
            y: held ? dragY : homeY
            Behavior on x { enabled: root.editing && !cell.held; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            Behavior on y { enabled: root.editing && !cell.held; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            QuickTile {
                anchors.fill: parent
                text: cell.modelData.t; themeIcon: cell.modelData.i
                available: cell.modelData.av ? cell.modelData.av() : true
                checked: cell.modelData.on()
                onClicked: cell.modelData.a()
                opacity: !cell.used ? 0.6 : available || root.editing ? 1 : 0.45
            }
            // en edición: esta capa toma el arrastre y tapa el clic normal
            MouseArea {
                anchors.fill: parent
                enabled: root.editing; visible: enabled
                cursorShape: cell.held ? Qt.ClosedHandCursor : cell.used ? Qt.OpenHandCursor : Qt.PointingHandCursor
                preventStealing: true
                property real gx: 0
                property real gy: 0
                onPressed: m => { gx = m.x; gy = m.y }
                onPositionChanged: m => {
                    if (!cell.used) return
                    if (!cell.held && Math.abs(m.x - gx) + Math.abs(m.y - gy) < 6) return
                    const p = mapToItem(root, m.x, m.y)
                    cell.dragX = p.x - gx; cell.dragY = p.y - gy
                    root.dragId = cell.tid
                    const c = p.x > root.width / 2 ? 1 : 0
                    const to = Math.max(0, Math.min(root.order.length - 1, Math.floor(p.y / (root.th + root.gap)) * 2 + c))
                    if (to !== cell.pos) { const o = root.order.filter(x => x !== cell.tid); o.splice(to, 0, cell.tid); root.order = o }
                }
                onReleased: {
                    if (cell.held) { root.dragId = ""; Prefs.set("ccTiles", root.order) }
                    else if (!cell.used) Prefs.set("ccTiles", root.on.concat([cell.tid]))
                }
                onCanceled: { root.dragId = ""; root.order = root.on }
            }
            Rectangle {
                visible: root.editing
                anchors { right: parent.right; top: parent.top; margins: -5 }
                width: 22; height: 22; radius: 11
                color: cell.used ? Theme.surfaceHighest : Theme.accentSolid
                border.width: 1; border.color: Theme.innerBorder
                Icon { anchors.centerIn: parent; themeName: cell.used ? "list-remove-symbolic" : "list-add-symbolic"; size: 12; tinted: !cell.used; color: cell.used ? Theme.textPrimary : "white" }
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                            onClicked: Prefs.set("ccTiles", cell.used ? root.on.filter(x => x !== cell.tid) : root.on.concat([cell.tid])) }
            }
        }
    }
    Txt { visible: root.editing && root.off.length > 0; y: root.onH + 12; width: parent.width; text: "Más controles"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
}
