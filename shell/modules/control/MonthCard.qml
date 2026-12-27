import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Calendario del panel de inicio: flechas o rueda cambian de mes, «Hoy» vuelve, y un clic en un día
// dice cuánto falta (o cuánto pasó).
Rectangle {
    id: root
    radius: Theme.radiusLg
    color: Theme.surfaceHigh
    border.width: 1; border.color: Theme.innerBorder
    height: 316

    // solo cambia al pasar la medianoche, no en cada tic del reloj
    readonly property int year: Clock.now.getFullYear()
    readonly property int month: Clock.now.getMonth()
    readonly property int today: Clock.now.getDate()

    property int shift: 0            // meses hacia adelante o atrás
    property int picked: 0           // día elegido del mes a la vista; 0 = ninguno
    readonly property date shown: new Date(year, month + shift, 1)
    readonly property int first: (shown.getDay() + 6) % 7
    readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
    readonly property int before: new Date(shown.getFullYear(), shown.getMonth(), 0).getDate()

    function go(n) {
        if (n === 0) return
        shift += n; picked = 0
        if (Prefs.calm) return
        slide.stop(); drift.x = n > 0 ? 24 : -24; grid.opacity = 0; slide.start()
    }
    function reset() { shift = 0; picked = 0 }
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1) }

    readonly property string hint: {
        const es = Qt.locale("es_ES")
        if (!picked) return "Selecciona un día para ver cuánto falta"
        const d = new Date(shown.getFullYear(), shown.getMonth(), picked)
        // Math.round: los días con cambio de hora no duran 24 h justas
        const n = Math.round((d - new Date(year, month, today)) / 86400000), a = Math.abs(n)
        const when = n === 0 ? "hoy" : n === 1 ? "mañana" : n === -1 ? "ayer" : (n > 0 ? "en " : "hace ") + a + " días"
        return cap(es.toString(d, "dddd d")) + " · " + when
    }

    StepWheel { onStep: dir => root.go(-dir) }

    Txt {
        x: Theme.space4; y: Theme.space3; height: 28
        width: nav.x - x - Theme.space2
        verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
        text: root.cap(Qt.locale("es_ES").standaloneMonthName(root.shown.getMonth())) + " " + root.shown.getFullYear()
        font.weight: Font.DemiBold
    }
    Row {
        id: nav
        anchors { right: parent.right; rightMargin: Theme.space3; top: parent.top; topMargin: Theme.space3 }
        spacing: Theme.space1
        Rectangle {
            visible: root.shift !== 0
            anchors.verticalCenter: parent.verticalCenter
            width: 48; height: 24; radius: 12
            color: Theme.tonalContainer
            Txt { anchors.centerIn: parent; width: implicitWidth; text: "Hoy"; color: Theme.inkOnTonal; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.go(-root.shift) }
            KeyArea { name: "Volver a hoy"; onActivated: root.go(-root.shift) }
        }
        IslandButton { width: 28; height: 28; padding: 7; label: "Mes anterior"; onClicked: root.go(-1); Icon { themeName: "go-previous-symbolic"; size: 14 } }
        IslandButton { width: 28; height: 28; padding: 7; label: "Mes siguiente"; onClicked: root.go(1); Icon { themeName: "go-next-symbolic"; size: 14 } }
    }

    readonly property real cw: (width - Theme.space3 * 2) / 7
    Row {
        x: Theme.space3; y: 48
        Repeater {
            model: ["L", "M", "X", "J", "V", "S", "D"]
            Txt { required property string modelData; width: root.cw; height: 20; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        }
    }
    Grid {
        id: grid
        x: Theme.space3; y: 72; columns: 7
        transform: Translate { id: drift }
        ParallelAnimation {
            id: slide
            NumberAnimation { target: drift; property: "x"; to: 0; duration: Motion.ambient; easing.type: Easing.OutCubic }
            NumberAnimation { target: grid; property: "opacity"; to: 1; duration: Motion.ambient; easing.type: Easing.OutCubic }
        }
        // siempre seis semanas: el panel no cambia de alto al pasar de mes
        Repeater {
            model: 42
            Item {
                id: cell
                required property int index
                readonly property int n: index - root.first + 1
                readonly property bool mine: n >= 1 && n <= root.days
                readonly property bool isToday: mine && root.shift === 0 && n === root.today
                readonly property bool isPicked: mine && n === root.picked
                width: root.cw; height: 34
                Rectangle {
                    anchors.centerIn: parent
                    width: 30; height: 30; radius: 15
                    color: cell.isToday ? Theme.accentSolid : cell.isPicked ? Theme.tonalContainer : area.containsMouse ? Theme.hoverTint : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
                Txt {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: cell.mine ? cell.n : cell.n < 1 ? root.before + cell.n : cell.n - root.days
                    opacity: cell.mine ? 1 : 0.35
                    font.pixelSize: Theme.labelSize + 1; font.features: { "tnum": 1 }
                    font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                    color: cell.isToday ? "white" : cell.isPicked ? Theme.inkOnTonal : cell.index % 7 >= 5 ? Theme.textSecondary : Theme.textPrimary
                }
                MouseArea {
                    id: area
                    anchors.fill: parent; enabled: cell.mine; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked = root.picked === cell.n ? 0 : cell.n
                }
            }
        }
    }
    Txt {
        anchors { left: parent.left; right: parent.right; leftMargin: Theme.space4; rightMargin: Theme.space4; bottom: parent.bottom; bottomMargin: Theme.space3 }
        text: root.hint
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight
    }
}
