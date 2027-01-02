import QtQuick
import "../theme"

// Opciones de un menú: mouse, flechas y Enter, con una sola marca que se desliza de una a otra.
//   MenuRows { width: 260; items: [{ t: "Abrir", i: "document-open-symbolic", k: "Enter", a: () => abrir() }, { sep: true }]; onChosen: cerrar() }
// t texto · i ícono · k atajo de teclado a la derecha · sub «›» · danger rojo · dim apagada · keep no cierra el menú
Item {
    id: root
    property var items: []
    property int rowHeight: Theme.hitSize
    property int current: -1
    signal chosen()
    implicitHeight: col.implicitHeight
    focus: true

    function usable(m) { return !!m && !m.sep && !m.dim }
    function step(d) {
        const n = items.length
        let i = current < 0 ? (d > 0 ? -1 : n) : current
        for (let k = 0; k < n; k++) { i = (i + d + n) % n; if (usable(items[i])) { current = i; return } }
    }
    function run(i) {
        const m = items[i]
        if (!usable(m)) return
        if (!m.keep) chosen()
        m.a()
    }
    function key(event) {
        if (event.key === Qt.Key_Down) step(1)
        else if (event.key === Qt.Key_Up) step(-1)
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && current >= 0) run(current)
        else return
        event.accepted = true
    }
    Keys.onPressed: event => key(event)

    Rectangle {
        id: mark
        readonly property Item at: root.current >= 0 ? rows.itemAt(root.current) : null
        readonly property bool danger: !!root.items[root.current]?.danger
        property bool glide: false      // recién aparecida va directo a su lugar
        onAtChanged: if (at) { glide = opacity > 0.1; y = at.y }
        width: root.width; height: root.rowHeight
        radius: Theme.radiusControl
        color: danger ? Qt.alpha(Theme.danger, 0.16) : Theme.surfaceHighest
        opacity: at ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on y { enabled: mark.glide; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }
    Column {
        id: col
        width: root.width
        Repeater {
            id: rows
            model: root.items
            Item {
                id: it
                required property var modelData
                required property int index
                readonly property color ink: modelData.danger ? Theme.error : Theme.textPrimary
                width: root.width
                height: modelData.sep ? 9 : root.rowHeight
                Accessible.role: modelData.sep ? Accessible.Separator : Accessible.MenuItem
                Accessible.name: modelData.t ?? ""
                Rectangle {
                    visible: !!it.modelData.sep
                    anchors.centerIn: parent
                    width: parent.width - Theme.space4; height: 1
                    color: Theme.dividerColor
                }
                Item {
                    visible: !it.modelData.sep
                    anchors.fill: parent
                    opacity: it.modelData.dim ? 0.45 : 1
                    Icon { id: ic; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: it.modelData.i ?? ""; size: 16; color: it.ink; tinted: !!it.modelData.danger }
                    Txt {
                        anchors { left: ic.right; leftMargin: Theme.space3; right: hint.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                        text: it.modelData.t ?? ""; color: it.ink; font.weight: Font.Medium; elide: Text.ElideRight
                    }
                    Txt {
                        id: hint
                        anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                        width: implicitWidth
                        text: it.modelData.sub ? "›" : it.modelData.k ?? ""
                        font.pixelSize: it.modelData.sub ? Theme.bodySize + 4 : Theme.labelSize
                        color: Theme.textSecondary
                    }
                    HoverHandler {
                        enabled: root.usable(it.modelData)
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered) root.current = it.index; else if (root.current === it.index) root.current = -1
                    }
                    TapHandler { onTapped: root.run(it.index) }
                }
            }
        }
    }
}
