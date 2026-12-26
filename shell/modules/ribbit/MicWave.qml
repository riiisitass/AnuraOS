import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Mientras Ribbit escucha, ocupa el lugar de la caja de texto: la onda de lo que oye y qué está pasando.
Item {
    id: root
    visible: Voice.active || Voice.error !== ""
    Row {
        id: bars
        visible: Voice.listening
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        readonly property int count: Math.max(8, Math.min(40, Math.floor((root.width - hint.implicitWidth - 24) / 6)))
        Repeater {
            model: bars.count
            Rectangle {
                required property int index
                readonly property real v: Voice.levels[Voice.levels.length - bars.count + index] ?? 0
                anchors.verticalCenter: parent.verticalCenter
                width: 3; radius: 1.5; color: Theme.accentPurple
                height: 3 + 25 * Math.min(1, v)
                opacity: 0.35 + 0.65 * index / bars.count
            }
        }
    }
    Txt {
        id: hint
        anchors.verticalCenter: parent.verticalCenter
        x: Voice.listening ? parent.width - width : 0
        width: Math.min(implicitWidth, parent.width)
        text: Voice.listening ? (Voice.hushed ? "Te escucho · silencié el sonido" : "Te escucho") : Voice.transcribing ? "Entendiendo lo que dijiste…" : Voice.error
        color: Theme.textSecondary; elide: Text.ElideRight
    }
}
