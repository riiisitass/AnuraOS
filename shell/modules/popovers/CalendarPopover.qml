import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Menú de la Isla Dinámica: fecha larga, calendario del mes y acceso a Ribbit AI.
// Se abre con clic izquierdo en la isla; el clic derecho va directo a Ribbit.
PopoverCard {
    id: pop
    name: "calendar"
    centered: true
    cardWidth: 320

    property date shownMonth: new Date()
    onOpenChanged: if (open) shownMonth = new Date()

    readonly property var locale: Qt.locale("es_ES")
    readonly property date today: new Date()

    function shift(n) { shownMonth = new Date(shownMonth.getFullYear(), shownMonth.getMonth() + n, 1) }
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1) }

    // Celdas: lunes primero, 6 semanas
    readonly property var cells: {
        const y = shownMonth.getFullYear(), m = shownMonth.getMonth()
        const first = (new Date(y, m, 1).getDay() + 6) % 7
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(y, m, 1 - first + i)
            out.push({ day: d.getDate(), inMonth: d.getMonth() === m,
                       isToday: d.toDateString() === today.toDateString() })
        }
        return out
    }

    // Fecha larga
    Column {
        width: parent.width
        spacing: 2
        Txt {
            width: parent.width
            text: Clock.time
            font.pixelSize: Theme.titleSize + 6
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Txt {
            width: parent.width
            text: pop.cap(pop.today.toLocaleDateString(pop.locale, "dddd d 'de' MMMM 'de' yyyy"))
            color: Theme.textSecondary
        }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.borderSpecular; opacity: 0.6 }

    // Mes y flechas
    Item {
        width: parent.width
        height: Theme.hitSize
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - nav.width
            text: pop.cap(pop.shownMonth.toLocaleDateString(pop.locale, "MMMM yyyy"))
            font.weight: Font.DemiBold
        }
        Row {
            id: nav
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            IslandButton { onClicked: pop.shift(-1); Txt { text: "‹"; width: implicitWidth; font.pixelSize: Theme.bodySize + 6 } }
            IslandButton { onClicked: pop.shift(1);  Txt { text: "›"; width: implicitWidth; font.pixelSize: Theme.bodySize + 6 } }
        }
    }

    Grid {
        id: grid
        width: parent.width
        columns: 7
        readonly property real cell: width / 7
        Repeater {
            model: ["L", "M", "X", "J", "V", "S", "D"]
            Txt {
                required property string modelData
                width: grid.cell; height: 24
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: modelData
                color: Theme.textSecondary
                font.pixelSize: Theme.labelSize
                font.weight: Font.Medium
            }
        }
        Repeater {
            model: pop.cells
            Item {
                required property var modelData
                width: grid.cell; height: 34
                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    visible: modelData.isToday
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentPurple }
                        GradientStop { position: 1.0; color: Theme.accentCyan }
                    }
                }
                Txt {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: modelData.day
                    color: modelData.isToday ? "white" : Theme.textPrimary
                    opacity: modelData.inMonth ? 1 : 0.35
                    font.weight: modelData.isToday ? Font.DemiBold : Font.Normal
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    // Acceso a Ribbit (también: clic derecho en la isla o Super + A)
    GlassButton {
        width: parent.width
        themeIcon: ""
        text: Ribbit.busy ? "Ribbit está pensando… ver respuesta" : "Preguntar a Ribbit AI"
        onClicked: Overlays.open(Ribbit.busy ? "ribbit-panel" : "ribbit-capsule")
    }
}
