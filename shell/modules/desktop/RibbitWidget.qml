import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Ribbit en el escritorio: se escribe la pregunta y la respuesta se abre en su panel.
Item {
    id: root
    required property var win
    // quieto mientras no piensa: siempre está a la vista, y animarlo gastaría todo el día
    RibbitOrb { id: orb; anchors.verticalCenter: parent.verticalCenter; size: 52; glow: false; reactive: false; state: Ribbit.busy ? "pensando" : "minimalista" }
    Rectangle {
        anchors { left: orb.right; leftMargin: Theme.space3; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 44; radius: 22; color: Theme.surfaceHighest
        border.width: 1; border.color: ti.activeFocus ? Theme.accentPurple : "transparent"
        TextInput {
            id: ti
            anchors { left: parent.left; leftMargin: Theme.space4; right: go.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
            clip: true; maximumLength: 400
            color: Theme.textPrimary; selectionColor: Qt.alpha(Theme.accentPurple, 0.5)
            font.family: root.win.ff; font.pixelSize: Theme.bodySize
            enabled: !Ribbit.busy
            function ask() { if (!text.trim() || Ribbit.busy) return; Ribbit.send(text); text = ""; Overlays.open("ribbit-panel") }
            onAccepted: ask()
            Txt { font.family: root.win.ff; anchors.fill: parent; visible: ti.text === ""; text: Ribbit.busy ? "Pensando…" : "Pregúntale a Ribbit…"; color: Theme.textSecondary }
        }
        Rectangle {
            id: go
            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            width: 32; height: 32; radius: 16; color: ti.text.trim() ? Theme.accentSolid : Theme.surfaceHigh
            Icon { anchors.centerIn: parent; name: "send"; size: 14; color: ti.text.trim() ? "white" : Theme.textSecondary }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ti.ask() }
        }
    }
}
