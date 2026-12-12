import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Bloquear, suspender, reiniciar y apagar. Reiniciar y apagar piden un segundo clic.
PopoverCard {
    id: pop
    name: "power"
    title: "Sesión"
    cardWidth: 260

    property string confirm: ""      // acción esperando confirmación
    onOpenChanged: confirm = ""
    Timer { id: confirmReset; interval: 3000; onTriggered: pop.confirm = "" }

    function run(a) {
        if ((a.id === "reboot" || a.id === "poweroff") && confirm !== a.id) {
            confirm = a.id
            confirmReset.restart()
            return
        }
        Overlays.close()
        Quickshell.execDetached(a.cmd)
    }

    Repeater {
        model: [
            { id: "lock",     label: "Bloquear",  icon: "lock",    cmd: ["sh", "-c", "pidof hyprlock || hyprlock"] },
            { id: "suspend",  label: "Suspender", icon: "suspend", cmd: ["systemctl", "suspend"] },
            { id: "reboot",   label: "Reiniciar", icon: "reboot",  cmd: ["systemctl", "reboot"] },
            { id: "poweroff", label: "Apagar",    icon: "power",   cmd: ["systemctl", "poweroff"] }
        ]
        Item {
            id: act
            required property var modelData
            readonly property bool asking: pop.confirm === modelData.id
            readonly property bool risky: modelData.id === "poweroff" || modelData.id === "reboot"
            width: pop.cardWidth - Theme.space4 * 2
            height: 40

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                color: act.asking ? Qt.alpha(Theme.error, 0.22)
                     : ah.hovered ? (act.risky ? Qt.alpha(Theme.error, 0.12) : Theme.hoverTint)
                     : "transparent"
                border.width: act.asking ? 1 : 0
                border.color: Qt.alpha(Theme.error, 0.6)
                Behavior on color { ColorAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            }
            Icon {
                id: ai
                anchors { left: parent.left; leftMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                name: act.modelData.icon
            }
            Txt {
                anchors { left: ai.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                text: act.asking ? "¿" + act.modelData.label + "? Clic de nuevo" : act.modelData.label
                color: act.asking ? Theme.error : Theme.textPrimary
                font.weight: act.asking ? Font.DemiBold : Font.Normal
            }
            HoverHandler { id: ah; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: pop.run(act.modelData) }
        }
    }
}
