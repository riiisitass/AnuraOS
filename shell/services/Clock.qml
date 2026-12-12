pragma Singleton
import QtQuick
import Quickshell

// Reloj único del shell. Un solo SystemClock para todos los módulos.
// (Se llama Clock y no SystemClock para no tapar el tipo de Quickshell.)
//
//   Txt { text: Clock.text }        // "22:04 · vie 11"
Singleton {
    id: root

    readonly property date now: clock.date
    readonly property string time: Qt.formatTime(now, "HH:mm")
    // "ddd" en español trae punto ("vie."): se quita para la barra
    readonly property string day: _es.toString(now, "ddd").replace(".", "")
    readonly property string date: day + " " + Qt.formatDate(now, "dd")
    readonly property string text: time + " · " + date
    readonly property string longDate: _es.toString(now, "dddd d 'de' MMMM")

    readonly property var _es: Qt.locale("es_ES")

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
