import QtQuick
import "../theme"

// Barra de desplazamiento fina: dónde vas en la página. Solo aparece si hay más de lo que cabe,
// se ensancha al acercar el puntero y se puede arrastrar.
//   ScrollThumb { flick: miLista; anchors { right: parent.right; rightMargin: 8 } }
Rectangle {
    id: root
    required property Flickable flick
    readonly property real room: flick.height - height
    readonly property real over: flick.contentHeight - flick.height
    readonly property bool held: area.containsMouse || area.pressed
    visible: flick.visible && over > 8
    y: flick.y + room * Math.max(0, Math.min(1, (flick.contentY - flick.originY) / Math.max(1, over)))
    width: held ? 8 : 4
    height: Math.max(36, flick.height * flick.height / Math.max(1, flick.contentHeight))
    radius: width / 2
    color: Theme.textSecondary
    opacity: held ? 0.8 : flick.moving ? 0.6 : 0.3
    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
    Behavior on width { NumberAnimation { duration: Motion.fast } }
    MouseArea {
        id: area
        anchors { fill: parent; margins: -6 }
        hoverEnabled: true; preventStealing: true
        property real grab: 0
        onPressed: m => grab = mapToItem(root.parent, 0, m.y).y - root.y
        onPositionChanged: m => {
            if (!pressed) return
            const k = (mapToItem(root.parent, 0, m.y).y - grab - root.flick.y) / Math.max(1, root.room)
            root.flick.contentY = root.flick.originY + Math.max(0, Math.min(1, k)) * root.over
        }
    }
}
