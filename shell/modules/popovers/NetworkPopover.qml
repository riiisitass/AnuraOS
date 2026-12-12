import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Estado de la red, interruptor de Wi-Fi y accesos rápidos.
PopoverCard {
    id: pop
    name: "network"
    title: "Red"

    // Conexión actual
    Item {
        width: parent.width
        height: 56
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: Theme.hoverTint
            border.width: 1
            border.color: Theme.borderSpecular
        }
        Rectangle {
            id: badge
            anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            width: 36; height: 36; radius: 18
            color: SystemStatus.online ? Qt.alpha(Theme.accentCyan, 0.22) : Theme.hoverTint
            Icon { anchors.centerIn: parent; name: SystemStatus.netKind }
        }
        Column {
            anchors { left: badge.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            spacing: 2
            Txt { width: parent.width; text: SystemStatus.netLabel; font.weight: Font.DemiBold }
            Txt {
                width: parent.width
                text: SystemStatus.wired ? "Conectado por cable"
                    : SystemStatus.wifi ? "Wi-Fi · señal " + Math.round(SystemStatus.wifiStrength * 100) + "%"
                    : "Sin conexión a internet"
                color: SystemStatus.online ? Theme.success : Theme.textSecondary
                font.pixelSize: Theme.labelSize + 1
            }
        }
    }

    // Interruptor de Wi-Fi
    Item {
        width: parent.width
        height: 40
        visible: SystemStatus.hasWifi
        Icon {
            id: wi
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            name: "wifi-device"
        }
        Txt {
            anchors { left: wi.right; leftMargin: Theme.space3; right: sw.left; verticalCenter: parent.verticalCenter }
            text: "Wi-Fi"
        }
        Rectangle {
            id: sw
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 44; height: 24; radius: 12
            color: SystemStatus.wifiEnabled ? Theme.accentPurple : Theme.hoverTint
            border.width: 1; border.color: Theme.borderSpecular
            Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            Rectangle {
                width: 18; height: 18; radius: 9
                anchors.verticalCenter: parent.verticalCenter
                x: SystemStatus.wifiEnabled ? parent.width - width - 3 : 3
                color: "white"
                Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }
            }
            TapHandler { onTapped: SystemStatus.setWifi(!SystemStatus.wifiEnabled) }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
    Txt {
        width: parent.width
        visible: !SystemStatus.hasWifi
        text: "Este equipo no tiene adaptador Wi-Fi"
        color: Theme.textSecondary
        font.pixelSize: Theme.labelSize + 1
    }

    Row {
        spacing: Theme.space2
        GlassButton {
            text: "Buscar redes"; icon: "refresh"
            onClicked: Quickshell.execDetached(["nmcli", "device", "wifi", "rescan"])
        }
        GlassButton {
            text: "Configuración"; icon: "settings"
            onClicked: { Quickshell.execDetached(["nm-connection-editor"]); Overlays.close() }
        }
    }
}
