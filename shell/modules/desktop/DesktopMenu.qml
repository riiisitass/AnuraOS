import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Menú contextual del escritorio (Figma Frames 7 y 29): aparece donde se hizo
// clic derecho. «Widgets ›» abre el selector de widgets al costado.
OverlayWindow {
    id: win
    name: "desktop-menu"
    onKeyPressed: event => rows.key(event)
    onOpenChanged: if (open) rows.current = -1

    // carpeta real del escritorio (xdg), la misma que muestran los íconos
    readonly property string deskSh: 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; '

    function run(cmd) { Overlays.close(); Quickshell.execDetached(["sh", "-c", cmd]) }

    readonly property var items: [
        { t: "Widgets",                  i: "view-app-grid-symbolic",      sub: true, a: () => Overlays.open("widgets") },
        { sep: true },
        { t: "Nueva carpeta",            i: "folder-new-symbolic",         a: () => { Overlays.close(); Desk.newFolder() } },
        { t: "Nuevo documento de texto", i: "document-new-symbolic",       a: () => { Overlays.close(); Desk.newItem("documento") } },
        { t: "Pegar",                    i: "edit-paste-symbolic",         k: "Ctrl+V",         a: () => { Overlays.close(); Desk.paste() } },
        { sep: true },
        { t: "Ordenar íconos por nombre", i: "view-sort-ascending-symbolic", a: () => { Overlays.close(); Prefs.set("iconOrder", []); Prefs.set("iconPos", ({})) } },
        { t: "Abrir terminal aquí",      i: "utilities-terminal-symbolic", a: () => win.run(win.deskSh + 'exec kitty --directory "$d"') },
        { t: "Abrir el escritorio en Archivos", i: "folder-open-symbolic", a: () => win.run(win.deskSh + 'exec thunar "$d"') },
        { sep: true },
        { t: "Cambiar fondo de pantalla", i: "preferences-desktop-wallpaper-symbolic", k: "Super+W", a: () => Overlays.open("wallpapers") },
        { t: "Personalizar",             i: "preferences-system-symbolic", k: "Super+I", a: () => Overlays.app("personalizar", "estilos") }
    ]

    // clic derecho en otra parte: el menú se muda ahí
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: m => { rows.current = -1; Desk.menuAt = Qt.point(m.x, m.y) }
    }

    GlassPanel {
        id: menu
        elevated: true
        blockInput: true
        tint: Prefs.solid ? Theme.menuSmoke : Theme.menuGlass
        borderColor: Theme.menuBorder
        radius: Theme.radiusPanel
        width: 290
        height: rows.implicitHeight + Theme.space2 * 2
        x: Math.min(Desk.menuAt.x, win.width - width - Theme.space3)
        y: Math.max(win.topZone, Math.min(Desk.menuAt.y, win.height - win.bottomZone - height - Theme.space3))
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.98
        transform: [
            Scale {
                origin.x: Math.max(0, Math.min(menu.width, Desk.menuAt.x - menu.x))
                origin.y: Math.max(0, Math.min(menu.height, Desk.menuAt.y - menu.y))
                xScale: menu.s; yScale: menu.s
            },
            Translate { y: win.shown ? 0 : 6; Behavior on y { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } } }
        ]
        Behavior on opacity { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }
        Behavior on s { NumberAnimation { duration: Motion.flyout; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.stdCurve } }

        MenuRows {
            id: rows
            x: Theme.space2; y: Theme.space2
            width: menu.width - Theme.space2 * 2
            items: win.items
        }
    }
}
