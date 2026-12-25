import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Micrófono de Ribbit: un toque para hablar, otro para terminar (también termina solo al callarte).
Rectangle {
    id: root
    width: 38; height: 38; radius: width / 2
    color: Voice.listening ? Theme.error : mh.hovered ? Theme.pressTint : "transparent"
    opacity: Voice.transcribing ? 0.5 : 1
    scale: mt.pressed ? 0.92 : 1
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    Accessible.role: Accessible.Button
    Accessible.name: Voice.listening ? "Terminar de hablar" : "Hablarle a Ribbit"
    Icon { anchors.centerIn: parent; themeName: "audio-input-microphone-symbolic"; size: 17; tinted: true; color: Voice.listening ? "white" : Theme.textPrimary }
    HoverHandler { id: mh; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: mt; onTapped: Voice.toggle() }
}
