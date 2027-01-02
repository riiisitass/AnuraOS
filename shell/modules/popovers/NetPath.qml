import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// El camino de la conexión: este equipo → router → internet. El tramo cortado sale en rojo con una ×:
// así se sabe si el problema está en la casa o en la compañía.
Item {
    id: path
    property bool live: false          // el panel está abierto
    property string router: "Router"
    property bool linked: false        // hay conexión con el router
    property bool outside: false       // y el router llega a internet
    height: 74
    readonly property real node: 44
    readonly property real gap: (width - node * 3) / 2

    Repeater {
        model: [path.linked, path.outside]
        Item {
            id: link
            required property int index
            required property bool modelData
            readonly property bool known: index === 0 || path.linked   // sin router no se sabe nada de internet
            x: path.node + index * (path.node + path.gap) + 8
            width: path.gap - 16; height: path.node
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 3; radius: 1.5
                color: link.modelData ? Qt.alpha(Theme.accentPurple, 0.45) : link.known ? Qt.alpha(Theme.error, 0.6) : Qt.alpha(Theme.textPrimary, 0.12)
                Behavior on color { ColorAnimation { duration: Motion.ambient } }
            }
            // el punto nace y se apaga en las orillas (antes saltaba de golpe al inicio y se notaba el
            // bucle) y recorre un tramo y luego el otro, como un mismo paquete que va a internet
            Rectangle {
                id: dot
                visible: link.modelData && !Prefs.calm
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 3.5; color: Theme.accentPurple
                opacity: 0
                readonly property int trip: Motion.drift / 2
                SequentialAnimation {
                    running: path.live && link.modelData && !Prefs.calm
                    loops: Animation.Infinite
                    PauseAnimation { duration: link.index * dot.trip }
                    ParallelAnimation {
                        NumberAnimation { target: dot; property: "x"; from: 0; to: link.width - dot.width; duration: dot.trip; easing.type: Easing.InOutSine }
                        SequentialAnimation {
                            NumberAnimation { target: dot; property: "opacity"; from: 0; to: 1; duration: dot.trip * 0.25; easing.type: Easing.OutQuad }
                            PauseAnimation { duration: dot.trip * 0.5 }
                            NumberAnimation { target: dot; property: "opacity"; to: 0; duration: dot.trip * 0.25; easing.type: Easing.InQuad }
                        }
                    }
                    PauseAnimation { duration: (1 - link.index) * dot.trip + dot.trip * 0.3 }
                }
            }
            Rectangle {
                visible: !link.modelData && link.known
                anchors.centerIn: parent
                width: 22; height: 22; radius: 11; color: Theme.error
                Icon { anchors.centerIn: parent; themeName: "window-close-symbolic"; size: 12; tinted: true; color: "white" }
            }
        }
    }
    Repeater {
        model: [
            { t: "Este equipo", i: "computer-symbolic", on: true },
            { t: path.router, i: SystemStatus.wired ? "network-wired-symbolic" : "network-wireless-signal-excellent-symbolic", on: path.linked },
            { t: "Internet", i: "network-workgroup-symbolic", on: path.outside }
        ]
        Item {
            id: stop
            required property int index
            required property var modelData
            x: index * (path.node + path.gap); width: path.node; height: path.height
            Rectangle {
                width: path.node; height: path.node; radius: width / 2
                color: stop.modelData.on ? Theme.accentSolid : Qt.alpha(Theme.textPrimary, 0.09)
                Behavior on color { ColorAnimation { duration: Motion.ambient } }
                Icon { anchors.centerIn: parent; themeName: stop.modelData.i; size: 20; tinted: true; color: stop.modelData.on ? "white" : Theme.textSecondary }
            }
            Txt {
                // los de las orillas se alinean con su borde: centrados se salían de la tarjeta
                width: 104
                x: stop.index === 0 ? 0 : stop.index === 2 ? parent.width - width : (parent.width - width) / 2
                y: path.node + 8
                horizontalAlignment: stop.index === 0 ? Text.AlignLeft : stop.index === 2 ? Text.AlignRight : Text.AlignHCenter
                elide: Text.ElideRight; text: stop.modelData.t
                font.pixelSize: Theme.labelSize; font.weight: Font.Medium
                color: stop.modelData.on ? Theme.textPrimary : Theme.textSecondary
            }
        }
    }
}
