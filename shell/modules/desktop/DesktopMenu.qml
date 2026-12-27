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
    keyboard: false

    // carpeta real del escritorio (xdg), la misma que muestran los íconos
    readonly property string deskSh: 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -d "$d" ] && [ "$d" != "$HOME" ] || d="$HOME/Escritorio"; '

    function run(cmd) { Overlays.close(); Quickshell.execDetached(["sh", "-c", cmd]) }

    readonly property var items: [
        { t: "Widgets",                  i: "view-app-grid-symbolic",      sub: true, a: () => Overlays.open("widgets") },
        { t: "Nueva carpeta",            i: "folder-new-symbolic",         a: () => { Overlays.close(); Desk.newFolder() } },
        { t: "Nuevo documento de texto", i: "document-new-symbolic",       a: () => { Overlays.close(); Desk.newItem("documento") } },
        { t: "Pegar",                    i: "edit-paste-symbolic",         k: "Ctrl+V",         a: () => { Overlays.close(); Desk.paste() } },
        // antes abría la carpeta personal: ahora el escritorio, como dice el menú
        { t: "Ordenar íconos por nombre", i: "view-sort-ascending-symbolic", a: () => { Overlays.close(); Prefs.set("iconOrder", []); Prefs.set("iconPos", ({})) } },
        { t: "Abrir terminal aquí",      i: "utilities-terminal-symbolic", a: () => win.run(win.deskSh + 'exec kitty --directory "$d"') },
        { t: "Abrir el escritorio en Archivos", i: "folder-open-symbolic", a: () => win.run(win.deskSh + 'exec thunar "$d"') },
        { sep: true },
        { t: "Cambiar fondo de pantalla", i: "preferences-desktop-wallpaper-symbolic", k: "Super+W", a: () => Overlays.open("wallpapers") },
        { t: "Personalizar",             i: "preferences-system-symbolic", k: "Super+I", a: () => Overlays.app("personalizar", "estilos") }
    ]

    GlassPanel {
        id: menu
        elevated: true
        blockInput: true
        // corre en anura-overlay, con blur real de Hyprland: vidrio translúcido, no una caja opaca
        tint: Theme.menuGlass
        borderColor: Theme.menuBorder
        radius: Theme.radiusLg
        width: 290
        height: col.implicitHeight + Theme.space2 * 2
        x: Math.min(Desk.menuAt.x, win.width - width - Theme.space3)
        y: Math.max(win.topZone, Math.min(Desk.menuAt.y, win.height - win.bottomZone - height - Theme.space3))
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.94
        // crece desde donde se hizo clic, también cuando cerca de un borde el menú se corre para caber
        transform: Scale {
            origin.x: Math.max(0, Math.min(menu.width, Desk.menuAt.x - menu.x))
            origin.y: Math.max(0, Math.min(menu.height, Desk.menuAt.y - menu.y))
            xScale: menu.s; yScale: menu.s
        }
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // una sola marca que se desliza de una opción a otra
        Rectangle {
            id: mark
            property Item at: null
            property bool glide: false      // recién aparecida va directo a su lugar
            onAtChanged: if (at) { glide = opacity > 0.1; y = col.y + at.y }
            x: col.x; width: col.width; height: Theme.hitSize + 4
            radius: Theme.radiusSm
            color: Theme.surfaceHighest
            opacity: at ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            Behavior on y { enabled: mark.glide; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        }
        Column {
            id: col
            x: Theme.space2; y: Theme.space2
            width: menu.width - Theme.space2 * 2
            Repeater {
                model: win.items
                Item {
                    id: it
                    required property var modelData
                    required property int index
                    width: col.width
                    height: modelData.sep ? 13 : Theme.hitSize + 4
                    Rectangle {
                        visible: !!it.modelData.sep
                        anchors.centerIn: parent
                        width: parent.width - Theme.space4; height: 1
                        color: Theme.dividerColor
                    }
                    Item {
                        visible: !it.modelData.sep
                        anchors.fill: parent
                        Icon { x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: it.modelData.i ?? ""; size: 16 }
                        Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70; text: it.modelData.t ?? ""; font.weight: Font.Medium }
                        // atajo de teclado real de esa acción, a la derecha
                        Txt { visible: !!it.modelData.k; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                            width: implicitWidth; text: it.modelData.k ?? ""; font.pixelSize: Theme.labelSize; color: Theme.textSecondary }
                        Txt { visible: !!it.modelData.sub; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                            width: implicitWidth; text: "›"; font.pixelSize: Theme.bodySize + 4; color: Theme.textSecondary }
                        HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) mark.at = it; else if (mark.at === it) mark.at = null }
                        TapHandler { onTapped: it.modelData.a() }
                    }
                }
            }
        }
    }
}
