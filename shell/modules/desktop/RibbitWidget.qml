import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Ribbit en el escritorio: se escribe la pregunta y la respuesta se abre en su panel.
// «Cápsula»: una sola pieza de cristal, con el texto directo encima. «Tarjeta»: su estado o lo último que
// respondió, el campo y tres acciones de un clic. Clic en Ribbit abre el panel; varios seguidos lo molestan.
Item {
    id: root
    required property var win
    // relleno suave sobre el cristal: de día un velo de tinta, no el blanco opaco de hoverTint
    readonly property color soft: Qt.alpha(Theme.textPrimary, Theme.isDark ? 0.1 : 0.07)
    readonly property bool card: win.o("style", "capsula") === "tarjeta"
    anchors.fill: parent

    component Face: RibbitOrb {
        // quieto de verdad mientras no piensa: siempre está a la vista, y respirar gastaría todo el día
        still: true; reactive: false
        // baila con la música, salvo con batería
        state: Ribbit.glance !== "" ? Ribbit.glance : Ribbit.dancing && !SystemStatus.onBattery ? "baila" : "quieto"
        talking: Ribbit.talking
        scale: fh.hovered ? 1.05 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        HoverHandler { id: fh; cursorShape: Qt.PointingHandCursor }
        // el campo cubre casi toda la cápsula: sin esto no había de dónde tomarla para moverla
        DragHandler {
            target: null; dragThreshold: 10
            onActiveTranslationChanged: if (active) root.win.dragTo(activeTranslation.x, activeTranslation.y)
            onActiveChanged: if (!active) root.win.drop()
        }
        Timer { id: openLater; interval: 280; onTriggered: Overlays.toggle("ribbit-panel") }
        TapHandler { onTapped: { Ribbit.poke(); if (tapCount > 1) openLater.stop(); else openLater.restart() } }
    }
    component Field: TextInput {
        id: ti
        readonly property bool full: text.trim() !== ""
        clip: true; maximumLength: 400
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.textPrimary; selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
        font.family: root.win.ff; font.pixelSize: Theme.bodySize
        enabled: !Ribbit.busy
        function ask() { if (!full || Ribbit.busy) return; Ribbit.send(text); text = ""; Overlays.open("ribbit-panel") }
        onAccepted: ask()
        HoverHandler { cursorShape: Qt.IBeamCursor }
        TextGrip { field: ti; host: root.win }
        Txt { font.family: root.win.ff; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: ti.text === ""; text: Ribbit.busy ? "Pensando…" : "Pregúntale a Ribbit…"; color: Theme.textSecondary; elide: Text.ElideRight }
    }
    component Send: Rectangle {
        property var field
        radius: width / 2
        color: field.full ? Theme.accentSolid : root.soft
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Icon { anchors.centerIn: parent; name: "send"; size: 15; color: parent.field.full ? "white" : Theme.textSecondary }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: parent.field.ask() }
    }

    Item {
        visible: !root.card
        anchors.fill: parent
        Face { id: f1; size: 44; anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter } }
        Field { id: t1; anchors { left: f1.right; leftMargin: Theme.space3; right: s1.left; rightMargin: Theme.space2; top: parent.top; bottom: parent.bottom } }
        Send { id: s1; field: t1; width: 40; height: 40; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } }
    }

    Column {
        visible: root.card
        anchors { fill: parent; leftMargin: 14; rightMargin: 14; topMargin: 13 }
        spacing: 8
        Item {
            width: parent.width; height: 36
            Face { id: f2; size: 36; anchors.verticalCenter: parent.verticalCenter }
            Column {
                anchors { left: f2.right; leftMargin: Theme.space3 - 2; right: parent.right; verticalCenter: parent.verticalCenter }
                Txt { font.family: root.win.ff; width: parent.width; text: "Ribbit"; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Txt { font.family: root.win.ff; width: parent.width; text: root.status; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight; maximumLineCount: 1 }
            }
        }
        Rectangle {
            width: parent.width; height: 34; radius: 17
            color: Theme.isDark ? root.soft : Qt.rgba(1, 1, 1, 0.32)      // de día, un velo claro: liviano y sin competir con los botones
            border.width: 1; border.color: t2.activeFocus ? Theme.accentPurple : "transparent"
            Field { id: t2; anchors { left: parent.left; leftMargin: Theme.space3 + 2; right: s2.left; rightMargin: Theme.space2; top: parent.top; bottom: parent.bottom } }
            Send { id: s2; field: t2; width: 26; height: 26; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } }
        }
        Row {
            id: chips
            width: parent.width; height: 28; spacing: 8
            Repeater {
                model: [{ t: "Traducir", i: "accessories-dictionary-symbolic", a: () => clip.running = true },
                        { t: "Revisar PC", i: "emblem-ok-symbolic", a: () => Ribbit.checkup() },
                        { t: "Limpiar", i: "user-trash-symbolic", a: () => Ribbit.cleanup() }]
                Rectangle {
                    id: chip
                    required property var modelData
                    width: (chips.width - 16) / 3; height: 28; radius: 14
                    color: ch.hovered ? Theme.tonalContainerHover : Theme.tonalContainer
                    opacity: Ribbit.busy ? 0.5 : 1
                    Row {
                        anchors.centerIn: parent; spacing: 6
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: chip.modelData.i; size: 13; tinted: true; color: Theme.inkOnTonal }
                        Txt { font.family: root.win.ff; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: chip.modelData.t; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; color: Theme.inkOnTonal }
                    }
                    HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                    TapHandler { enabled: !Ribbit.busy; onTapped: chip.modelData.a() }
                }
            }
        }
    }

    // un archivo soltado en el widget: lo lee en el panel
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onEntered: d => { Doc.offered = d.hasUrls; d.accept(Qt.CopyAction) }
        onExited: Doc.offered = false
        onDropped: d => { Doc.offered = false; d.accept(Qt.CopyAction); Doc.drop(d.urls, "") }
    }

    // «Listo», o el comienzo de lo último que respondió
    readonly property string status: {
        if (Ribbit.busy) return "Pensando…"
        const n = Ribbit.messages.count
        const m = n > 0 ? Ribbit.messages.get(n - 1) : null
        return m && m.role === "assistant" ? m.text.replace(/```[\s\S]*?```/g, " ").replace(/[*_`#]/g, "").replace(/\s+/g, " ").trim().slice(0, 120) || "Listo" : "Listo"
    }
    // «Traducir»: lo que esté copiado (translate avisa si no hay nada)
    Process {
        id: clip
        command: ["sh", "-c", "wl-paste -n -t text 2>/dev/null | head -c 4000"]
        stdout: StdioCollector { onStreamFinished: Ribbit.translate(text) }
    }
}
