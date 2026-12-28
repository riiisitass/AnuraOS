import QtQuick
import "../theme"
import "../services"

// Un día de mediodía a mediodía, con las horas de silencio pintadas: la noche queda entera al centro.
// Cada orilla se arrastra; con el teclado, flechas.
Item {
    id: band
    property int from: 22
    property int to: 7
    signal picked(int from, int to)
    height: 62
    readonly property real inset: 12
    readonly property real w: width - inset * 2
    // lo que se ve mientras se arrastra; se guarda al soltar
    property int a: from
    property int b: to
    onFromChanged: a = from
    onToChanged: b = to
    function px(h) { return inset + (h + 12) % 24 / 24 * w }
    function hourAt(x) { return (Math.round(Math.max(0, Math.min(1, (x - inset) / w)) * 24) + 12) % 24 }
    function hh(h) { return Clock.text24(h + ":00") }

    Rectangle {
        id: rail
        x: band.inset; width: band.w; height: 26; radius: 13
        color: Qt.alpha(Theme.textPrimary, 0.08)
    }
    // si cruza el mediodía son dos tramos
    Repeater {
        model: band.a === band.b ? [] : band.px(band.a) < band.px(band.b) ? [[band.px(band.a), band.px(band.b)]] : [[band.inset, band.px(band.b)], [band.px(band.a), band.inset + band.w]]
        Rectangle {
            required property var modelData
            x: modelData[0]; width: Math.max(0, modelData[1] - modelData[0]); height: 26; radius: 13
            color: Theme.accentSolid
            Icon { anchors.centerIn: parent; visible: parent.width > 40; themeName: "weather-clear-night-symbolic"; size: 14; tinted: true; color: "white" }
        }
    }
    // la hora de ahora
    Rectangle {
        x: band.inset + ((Clock.now.getHours() + Clock.now.getMinutes() / 60 + 12) % 24) / 24 * band.w - 1; y: -3
        width: 2; height: 32; radius: 1; color: Theme.warning
    }
    Repeater {
        model: [12, 18, 0, 6]
        Txt {
            required property int modelData
            width: 56; x: Math.max(0, band.px(modelData) - (modelData === 12 ? 12 : 28)); y: 38
            horizontalAlignment: modelData === 12 ? Text.AlignLeft : Text.AlignHCenter
            text: Prefs.clock12h ? Clock.hourText(modelData) : band.hh(modelData); color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.features: { "tnum": 1 }
        }
    }
    Repeater {
        model: 2
        Rectangle {
            id: grip
            required property int index
            readonly property int hour: index === 0 ? band.a : band.b
            x: band.px(hour) - width / 2; y: 13 - height / 2
            width: gripA.pressed ? 34 : 30; height: width; radius: width / 2
            color: "white"; border.width: 2; border.color: Theme.accentSolid
            Txt { anchors.centerIn: parent; width: implicitWidth; text: Prefs.clock12h ? grip.hour % 12 || 12 : grip.hour; color: "#1B2333"; font.pixelSize: Theme.labelSize; font.weight: Font.Bold }
            function move(h) { if (h === (index === 0 ? band.b : band.a)) return; if (index === 0) band.a = h; else band.b = h }
            MouseArea {
                id: gripA
                anchors { fill: parent; margins: -6 }
                cursorShape: Qt.SizeHorCursor; preventStealing: true
                onPositionChanged: m => { if (pressed) grip.move(band.hourAt(mapToItem(band, m.x, 0).x)) }
                onReleased: band.picked(band.a, band.b)
            }
            KeyArea {
                name: (grip.index === 0 ? "El silencio empieza a las " : "El silencio termina a las ") + band.hh(grip.hour); role: Accessible.Slider; radius: 15
                Keys.onLeftPressed: { grip.move((grip.hour + 23) % 24); band.picked(band.a, band.b) }
                Keys.onRightPressed: { grip.move((grip.hour + 1) % 24); band.picked(band.a, band.b) }
            }
        }
    }
}
