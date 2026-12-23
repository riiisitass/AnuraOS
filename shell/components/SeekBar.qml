import QtQuick
import "../theme"
import "../services"

// Barra de avance fina que se arrastra: engrosa al pasar el puntero y salta al soltar.
Item {
    id: root
    property real dragFrac: -1
    readonly property bool dragging: dragFrac >= 0
    readonly property real shown: dragging ? dragFrac : Media.progress
    readonly property bool can: Media.active && (Media.player?.canSeek ?? false) && Media.length > 0
    implicitHeight: 3
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: root.can && (hv.hovered || root.dragging) ? 6 : 3; radius: height / 2
        color: Theme.surfaceHighest
        Rectangle { width: parent.width * root.shown; height: parent.height; radius: height / 2; color: Theme.textPrimary }
    }
    MouseArea {
        id: ma
        anchors.fill: parent; anchors.topMargin: -9; anchors.bottomMargin: -9
        enabled: root.can
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function frac(m) { return Math.max(0, Math.min(1, m.x / width)) }
        onPressed: m => root.dragFrac = frac(m)
        onPositionChanged: m => { if (pressed) root.dragFrac = frac(m) }
        onReleased: m => { Media.seekTo(frac(m)); root.dragFrac = -1 }
        onCanceled: root.dragFrac = -1
        HoverHandler { id: hv }
    }
}
