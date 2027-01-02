import QtQuick
import "../theme"
import "../services"

// Letra que avanza con la canción: el verso actual sube deslizándose. Clic en un verso: salta ahí.
// La rueda deja mirar otros versos y a los 4 s vuelve al actual.
ListView {
    id: root
    property string family: Theme.fontUi
    property int nowSize: Theme.bodySize + 2
    property int restSize: Theme.bodySize
    readonly property bool synced: Media.lyrics.length > 0 && Media.lyrics[0].t >= 0
    readonly property int cur: synced ? Media.lyricIndex : -1

    clip: true
    interactive: false          // el arrastre es del widget, no de la lista
    spacing: Theme.space2
    model: Media.lyricsState === "ok" ? Media.lyrics : []
    cacheBuffer: 400

    // un instante después: el verso anterior se achica y corre a los demás hacia arriba
    onCurChanged: if (!peek.running) settle.restart()
    Timer { id: settle; interval: 40; onTriggered: root.follow() }
    onModelChanged: { slide.stop(); peek.stop(); Qt.callLater(() => { if (root.count > 0) root.positionViewAtIndex(Math.max(0, root.cur), ListView.Beginning) }) }
    function follow() {
        const i = Math.max(0, cur), it = itemAtIndex(i)
        if (!it) { slide.stop(); positionViewAtIndex(i, ListView.Beginning); return }
        slide.to = it.y; slide.restart()
    }
    NumberAnimation { id: slide; target: root; property: "contentY"; duration: Motion.release; easing.type: Easing.OutCubic
                      // el verso anterior se achicó en el camino: se ajusta para que el actual no quede cortado arriba
                      onFinished: Qt.callLater(() => { root.forceLayout(); if (root.count > 0 && !peek.running) root.positionViewAtIndex(Math.max(0, root.cur), ListView.Beginning) }) }
    Timer { id: peek; interval: 4000; onTriggered: if (root.synced) root.follow() }
    WheelHandler {
        enabled: root.count > 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            slide.stop(); peek.restart()
            const top = root.originY, end = Math.max(top, top + root.contentHeight - root.height)
            root.contentY = Math.max(top, Math.min(end, root.contentY - e.angleDelta.y / 3))
        }
    }

    delegate: Txt {
        id: line
        required property var modelData
        required property int index
        readonly property bool now: root.synced ? index === root.cur : false
        width: ListView.view.width
        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        font.family: root.family
        font.pixelSize: now ? root.nowSize : root.restSize
        font.weight: now ? Font.Bold : Font.Normal
        text: modelData.s
        color: now || lh.hovered ? Theme.textPrimary : Theme.textSecondary
        // el que no cabe entero abajo no se asoma cortado
        readonly property bool fits: now || y + height <= root.contentY + root.height + 2
        // los versos se apagan según lo lejos que están del actual: la vista se centra en lo que suena
        readonly property int gap: root.synced && root.cur >= 0 ? Math.abs(index - root.cur) : 0
        opacity: !fits ? 0 : now || lh.hovered ? 1 : !root.synced ? 0.8 : gap === 1 ? 0.66 : gap === 2 ? 0.46 : 0.3
        Behavior on opacity { enabled: !Prefs.calm; NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        HoverHandler { id: lh; enabled: root.synced; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: root.synced; onTapped: { peek.stop(); Media.seekSec(line.modelData.t) } }
    }
}
