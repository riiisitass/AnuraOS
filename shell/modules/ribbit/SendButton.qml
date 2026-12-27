import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Enviar, y mientras Ribbit responde, detener. Sin nada escrito queda en gris, con la flecha igual de visible.
Rectangle {
    id: root
    signal clicked()
    property bool ready: false           // hay algo que enviar
    property bool stops: false           // aquí también se detiene la respuesta
    readonly property bool stopping: stops && Ribbit.busy
    readonly property bool lit: ready || stopping
    width: 38; height: 38; radius: width / 2
    color: lit ? (hover.hovered ? Qt.lighter(Theme.accentSolid, 1.08) : Theme.accentSolid) : Theme.pressTint
    scale: tap.pressed ? 0.92 : 1
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    Icon {
        anchors.centerIn: parent
        themeName: root.stopping ? "media-playback-stop-symbolic" : "go-up-symbolic"; size: root.stopping ? 15 : 18
        tinted: true; color: root.lit ? "white" : Theme.textSecondary
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.clicked() }
    KeyArea { name: root.stopping ? "Detener la respuesta" : "Enviar"; radius: root.radius; onActivated: root.clicked() }
}
