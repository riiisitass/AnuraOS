import QtQuick
import "../theme"
import "../services"

// Un mouse dibujado que se enciende con lo que aprietas: sirve para ver qué botón manda y si todos funcionan.
Item {
    id: pad
    property bool lefty: false         // para zurdos: el botón que manda es el derecho
    property int btn: Qt.NoButton
    property string last: ""
    property int spin: 0
    implicitWidth: 104; implicitHeight: 150
    readonly property bool mainOn: btn === Qt.LeftButton
    readonly property bool altOn: btn === Qt.RightButton
    Timer { id: off; interval: 700; onTriggered: { pad.btn = Qt.NoButton; pad.spin = 0 } }

    Rectangle {
        id: body
        anchors.centerIn: parent; width: 92; height: 142; radius: 46
        color: Qt.alpha(Theme.textPrimary, 0.06); border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.28)
        // los dos botones: mitades de arriba, recortadas por la forma del cuerpo
        Repeater {
            model: 2
            Item {
                id: half
                required property int index
                readonly property bool main: (index === 1) === pad.lefty
                readonly property bool on: main ? pad.mainOn : pad.altOn
                x: index * 46 + 1; y: 1; width: 45; height: 61; clip: true
                Rectangle {
                    x: half.index ? -45 : 0; width: 90; height: 140; radius: 45
                    color: half.on ? Theme.accentSolid : half.main ? Qt.alpha(Theme.accentPurple, 0.30) : "transparent"
                    Behavior on color { enabled: !Prefs.calm; ColorAnimation { duration: Motion.press } }
                }
            }
        }
        Rectangle { x: 1; y: 62; width: 90; height: 1; color: Qt.alpha(Theme.textPrimary, 0.22) }
        Rectangle { x: 46; y: 1; width: 1; height: 61; color: Qt.alpha(Theme.textPrimary, 0.22) }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: 20; width: 14; height: 30; radius: 7
            color: pad.spin !== 0 || pad.btn === Qt.MiddleButton ? Theme.accentSolid : Theme.surfaceHighest; border.width: 1; border.color: Qt.alpha(Theme.textPrimary, 0.28)
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 12 + pad.spin * 7; width: 6; height: 6; radius: 3; color: Theme.textPrimary
                        Behavior on y { enabled: !Prefs.calm; NumberAnimation { duration: Motion.press } } }
        }
    }
    MouseArea {
        anchors.fill: parent; acceptedButtons: Qt.AllButtons; cursorShape: Qt.PointingHandCursor
        onPressed: e => { off.stop(); pad.spin = 0; pad.btn = e.button
            pad.last = e.button === Qt.LeftButton ? "Clic principal" : e.button === Qt.RightButton ? "Clic del menú" : e.button === Qt.MiddleButton ? "Clic con la rueda" : "Botón lateral" }
        onReleased: off.restart()
        onCanceled: off.restart()
    }
    // sin frenar el desplazamiento de la página
    WheelHandler { blocking: false; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => { if (!e.angleDelta.y) return; pad.spin = e.angleDelta.y > 0 ? -1 : 1; pad.last = e.angleDelta.y > 0 ? "Rueda hacia arriba" : "Rueda hacia abajo"; off.restart() } }
}
