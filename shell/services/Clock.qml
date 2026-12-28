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
    readonly property string time: hm(now, Prefs.clockSeconds)
    // cualquier hora que se le muestre a la persona, en el formato que eligió. bare: sin «a. m.» (la hora grande del bloqueo)
    function hm(d, seconds, bare) {
        if (!Prefs.clock12h) return Qt.formatTime(d, seconds ? "HH:mm:ss" : "HH:mm")
        const h = d.getHours()
        return (h % 12 || 12) + Qt.formatTime(d, seconds ? ":mm:ss" : ":mm") + (bare ? "" : h < 12 ? " a. m." : " p. m.")
    }
    // una hora guardada como «7:21» o como número, en el formato elegido
    function text24(s) { const m = /^(\d+):(\d+)/.exec(s || ""); return m ? hm(new Date(2000, 0, 1, +m[1], +m[2])) : s || "" }
    function hourText(h) { return Prefs.clock12h ? (h % 12 || 12) + (h < 12 ? " a. m." : " p. m.") : String(h).padStart(2, "0") + " h" }
    // «las 9:00», «la 1:30 p. m.»
    function theHour(d) { return (Prefs.clock12h && d.getHours() % 12 === 1 ? "la " : "las ") + hm(d) }
    // "ddd" en español trae punto ("vie."): se quita para la barra
    readonly property string day: _es.toString(now, "ddd").replace(".", "")
    // el día del mes, de la fecha local (Qt.formatDate la pasaba a UTC: en Chile, desde las 21:00 salía
    // el número de mañana junto al nombre de hoy, «lun 15»)
    readonly property string date: day + " " + String(now.getDate()).padStart(2, "0")
    readonly property string text: time + " · " + date
    readonly property string longDate: _es.toString(now, "dddd d 'de' MMMM")

    readonly property var _es: Qt.locale("es_ES")

    // el inicio de sesión no puede leer estas preferencias: se le deja anotado (system/etc/tmpfiles.d/anura-inicio.conf)
    readonly property bool _h12: Prefs.clock12h
    function _tell() {
        Quickshell.execDetached(["sh", "-c", 'f=/var/lib/anura/reloj12; [ -w "$f" ] && [ "$(cat "$f")" != "$1" ] && echo "$1" > "$f"', "sh", _h12 ? "1" : "0"])
    }
    on_H12Changed: _tell()
    Component.onCompleted: _tell()

    SystemClock {
        id: clock
        // segundos solo si se piden: un tic por minuto ahorra CPU
        precision: Prefs.clockSeconds || root.needSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
