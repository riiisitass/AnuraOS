pragma Singleton
import QtQuick
import Quickshell
import "."

// Reloj único del shell. Un solo SystemClock para todos los módulos.
// (Se llama Clock y no SystemClock para no tapar el tipo de Quickshell.)
//
//   Txt { text: Clock.text }        // "22:04 · vie 11"
Singleton {
    id: root

    readonly property date now: clock.date
    property bool needSeconds: false       // el widget de reloj con segundos lo pide
    // 12 h a mano: en Qt «h» solo pasa a 12 horas si el formato lleva AP, y AP sale en inglés
    readonly property string time: Prefs.clock12h
        ? (now.getHours() % 12 || 12) + Qt.formatTime(now, Prefs.clockSeconds ? ":mm:ss" : ":mm") + (now.getHours() < 12 ? " a. m." : " p. m.")
        : Qt.formatTime(now, Prefs.clockSeconds ? "HH:mm:ss" : "HH:mm")
    // "ddd" en español trae punto ("vie."): se quita para la barra
    readonly property string day: _es.toString(now, "ddd").replace(".", "")
    // el día del mes, de la fecha local (Qt.formatDate la pasaba a UTC: en Chile, desde las 21:00 salía
    // el número de mañana junto al nombre de hoy, «lun 15»)
    readonly property string date: day + " " + String(now.getDate()).padStart(2, "0")
    readonly property string text: time + " · " + date
    readonly property string longDate: _es.toString(now, "dddd d 'de' MMMM")

    readonly property var _es: Qt.locale("es_ES")

    SystemClock {
        id: clock
        // segundos solo si se piden: un tic por minuto ahorra CPU
        precision: Prefs.clockSeconds || root.needSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
