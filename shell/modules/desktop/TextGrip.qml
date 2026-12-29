import QtQuick

// Sobre el texto de un widget: un clic escribe ahí, arrastrar mueve el widget. El campo se quedaba con el arrastre y la
// nota, las tareas y Ribbit parecían fijos al escritorio. Mientras se escribe se aparta, para poder seleccionar.
MouseArea {
    id: root
    required property var field
    required property var host          // el widget (DeskWidget)
    property bool moving: false
    property point start
    anchors.fill: parent
    visible: !field.activeFocus
    preventStealing: true
    cursorShape: moving ? Qt.ClosedHandCursor : Qt.IBeamCursor
    function g(m) { const p = mapToItem(null, m.x, m.y); return Qt.point(p.x + host.margins.left, p.y + host.margins.top) }
    onPressed: m => { moving = false; start = g(m) }
    onPositionChanged: m => {
        if (!pressed) return
        const p = g(m)
        if (!moving && Math.hypot(p.x - start.x, p.y - start.y) < 10) return
        moving = true
        host.dragTo(p.x - start.x, p.y - start.y)
    }
    onReleased: if (moving) host.drop()
    onCanceled: if (moving) { moving = false; host.drop() }
    onClicked: m => {
        if (moving) { moving = false; return }
        field.forceActiveFocus()
        field.cursorPosition = field.positionAt(m.x, m.y)
    }
}
