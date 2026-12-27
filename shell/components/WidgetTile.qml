import QtQuick
import "../theme"
import "../services"

// Tarjeta para elegir un widget: miniatura, nombre y si está puesto (galería y Personalizar › Widgets).
// Con `loose`, además se arrastra: avisa con dragBegan/dragMoved/dropped en coordenadas de la ventana.
Rectangle {
    id: tile
    required property var info          // entrada de Desk.catalog
    property bool loose: false
    readonly property bool on: Desk.has(info.id)
    readonly property bool hovered: th.hovered || keys.activeFocus
    readonly property var pile: on ? Desk.mates(info.id).filter(m => m !== info.id).map(m => Desk.info(m)?.name ?? "") : []
    signal picked()
    signal dragBegan()
    signal dragMoved(real x, real y)
    signal dropped(real x, real y)
    signal dragLost()

    height: 164
    radius: Theme.radiusMd
    color: hovered ? Theme.pressTint : Theme.hoverTint
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    border.width: on ? 2 : 1
    border.color: on ? Theme.accentPurple : Theme.borderSpecular
    scale: tap.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutQuad } }

    Rectangle {
        x: Theme.space2; y: Theme.space2
        width: parent.width - Theme.space2 * 2; height: tile.height - 72
        radius: Theme.radiusXs + 2
        color: Theme.sunken(0.28)
        clip: true
        WidgetThumb {
            anchors.centerIn: parent; kind: tile.info.id
            scale: tile.hovered && !Prefs.calm ? 1.06 : 1
            Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        }
        // puesto: visto. Al pasar el puntero dice qué hará el clic
        Rectangle {
            anchors { right: parent.right; top: parent.top; margins: 6 }
            visible: scale > 0.02
            scale: tile.on || tile.hovered ? 1 : 0
            Behavior on scale { enabled: !Prefs.calm; NumberAnimation { duration: Motion.release; easing.type: Easing.OutBack } }
            width: 20; height: 20; radius: 10
            color: tile.on ? Theme.accentSolid : Theme.surfaceHighest
            Icon { anchors.centerIn: parent; size: 11; tinted: true; color: tile.on ? "white" : Theme.textPrimary
                   themeName: !tile.on ? "list-add-symbolic" : tile.hovered ? "list-remove-symbolic" : "object-select-symbolic" }
        }
    }
    Column {
        x: Theme.space3; y: tile.height - 58; width: parent.width - x * 2; spacing: 1
        Txt { width: parent.width; text: tile.info.name; font.weight: Font.DemiBold; elide: Text.ElideRight }
        Txt { width: parent.width; text: tile.pile.length ? "En una pila con " + tile.pile.join(" y ") : tile.info.desc; color: Theme.textSecondary
              font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
    }
    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: tile.picked() }
    DragHandler {
        id: dh
        enabled: tile.loose && !tile.on
        target: null
        dragThreshold: 10
        property point at
        onActiveChanged: if (active) tile.dragBegan(); else tile.dropped(at.x, at.y)
        onCentroidChanged: if (active) { at = centroid.scenePosition; tile.dragMoved(at.x, at.y) }
        onCanceled: tile.dragLost()
    }
    KeyArea { id: keys; name: tile.info.name + ". " + tile.info.desc; role: Accessible.CheckBox; checked: tile.on; onActivated: tile.picked() }
}
