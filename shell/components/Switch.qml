import QtQuick
import "../theme"

// Interruptor tonal: cápsula sin borde; acento plano encendido, plano tonal apagado.
Rectangle {
    id: root
    property bool checked: false
    property string label: ""        // qué enciende, para el lector de pantalla
    signal toggled(bool on)
    width: 44; height: 26; radius: 13
    // apagado en modo claro: surfaceHighest es casi el blanco de las tarjetas y solo se veía la perilla;
    // un gris pizarra translúcido deja ver la cápsula sobre cualquier tarjeta clara
    color: checked ? Theme.accentSolid : (Theme.isDark ? Theme.surfaceHighest : Theme.inkA(0.16))
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    // perilla con forma según el estado: chica apagada, grande encendida, más grande al presionar
    property real stretch: 0
    onCheckedChanged: squash.restart()
    SequentialAnimation {
        id: squash
        NumberAnimation { target: root; property: "stretch"; to: 8; duration: Motion.shake; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "stretch"; to: 0; duration: Motion.press; easing.type: Easing.OutBack }
    }
    Rectangle {
        property real d: ma.pressed ? 22 : root.checked ? 20 : 14
        width: d + root.stretch; height: d; radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 3 : (ma.pressed ? 2 : 6)
        color: root.checked ? "white" : Theme.textSecondary
        Behavior on x { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on d { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }
    MouseArea { id: ma; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.checked) }
    KeyArea { name: root.label; role: Accessible.CheckBox; checked: root.checked; onActivated: root.toggled(!root.checked) }
}
