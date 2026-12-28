pragma Singleton
import QtQuick
import Quickshell

// Cuándo es de noche para el modo oscuro y la luz nocturna automáticos: horas fijas, o el amanecer y el
// atardecer reales de tu zona («Según el sol»). Los trae el clima una vez al día y quedan guardados: sin
// internet se usan los últimos conocidos y, si nunca hubo, las horas fijas.
Singleton {
    id: root
    readonly property int mins: Clock.now.getHours() * 60 + Clock.now.getMinutes()
    readonly property var times: {
        const m = Prefs.sunSchedule ? /(\d+):(\d+) (\d+):(\d+)$/.exec(Prefs.sunTimes) : null
        return m ? { rise: +m[1] * 60 + +m[2], set: +m[3] * 60 + +m[4] } : null
    }
    readonly property bool dark: times ? mins < times.rise || mins >= times.set : mins >= 19 * 60 || mins < 7 * 60
    readonly property bool night: times ? dark : mins >= 20 * 60 || mins < 7 * 60
    readonly property string label: times ? Prefs.sunTimes.replace(/^\S+ (\S+) (\S+)$/, (_, a, b) => "amanece a las " + Clock.text24(a) + " y anochece a las " + Clock.text24(b)) : ""

    // se pide al activarlo y luego una vez al día (si no hay red, se reintenta cada hora)
    readonly property string today: Qt.formatDate(Clock.now, "yyyy-MM-dd")
    readonly property bool stale: Prefs.sunSchedule && !Prefs.sunTimes.startsWith(today)
    readonly property int hour: Clock.now.getHours()
    function ask() { if (stale) { Weather.refresh(); store() } }
    // una sola vez por día: si la hora cambiara un minuto justo al anochecer, el tema iría y volvería
    function store() { if (stale && Weather.fetched > 0 && Weather.sunrise && Weather.sunset) Prefs.set("sunTimes", today + " " + Weather.sunrise + " " + Weather.sunset) }
    onStaleChanged: Qt.callLater(ask)
    onHourChanged: Qt.callLater(ask)
    Connections { target: Weather; function onFetchedChanged() { root.store() } }
}
