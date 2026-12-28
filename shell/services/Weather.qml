pragma Singleton
import QtQuick
import "../theme"
import Quickshell
import Quickshell.Io

// Clima actual (wttr.in; la ciudad elegida en Personalizar › Widgets o, sin elegir, la de la conexión). Se pide como mucho cada 30 min
// y solo cuando alguien lo muestra (refresh()). Sin red: temp vacía.
Singleton {
    id: root
    property string temp: ""
    property string desc: ""
    property string place: ""
    property string where: ""         // lugar completo que respondió el servicio: «Concepcion, Bio-Bio, Chile»
    property string problem: ""       // por qué no se pudo usar la ciudad pedida
    property string trying: ""        // ciudad que se está probando (se guarda solo si existe)
    property bool changing: false
    readonly property bool searching: changing
    function choose(city) {
        problem = ""; trying = city; changing = true
        ask()
    }
    // con otra petición en curso, se pide al terminar esa
    function ask() { if (proc.running) proc.again = true; else proc.running = true }
    // las preferencias se leen después de arrancar, y otra copia restaurada puede traer otra ciudad
    readonly property string _city: Prefs.weatherCity
    on_CityChanged: if (!changing && (temp !== "" || proc.running)) { fetched = 0; ask() }
    property string range: ""
    property string icon: "weather-overcast-symbolic"
    property real fetched: 0
    // pronóstico: hoy y los dos días siguientes [{ day: "sáb", max, min, icon, desc }]
    property var days: []
    // próximas horas (de a tres, como las entrega wttr.in): [{ t: "Ahora" | "21 h", temp, icon }]
    property var hours: []
    property string feels: ""         // sensación térmica
    property string sunrise: ""
    property string sunset: ""
    function iconFor(code) {
        return code === 113 ? "weather-clear-symbolic"
             : code === 116 ? "weather-few-clouds-symbolic"
             // solo 200 y de 386 en adelante traen truenos: la llovizna (266, 296) y la niebla (248) salían como tormenta
             : code === 200 || code >= 386 ? "weather-storm-symbolic"
             : [176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].includes(code) ? "weather-showers-symbolic"
             : [179, 182, 185, 227, 230, 281, 284, 311, 314, 317].includes(code) || (code >= 320 && code < 380) ? "weather-snow-symbolic"
             : "weather-overcast-symbolic"
    }

    // color del ícono según el tiempo: sol amarillo, lluvia celeste, tormenta morada, nieve y nubes neutras
    function tintFor(icon) {
        return icon.indexOf("clear") >= 0 || icon.indexOf("few-clouds") >= 0 ? Theme.warning
             : icon.indexOf("showers") >= 0 ? Theme.accentCyan
             : icon.indexOf("storm") >= 0 ? Theme.accentPurple
             : Theme.textPrimary
    }

    // un fallo de red no borra lo último (sirve unas horas) y se reintenta a los 5 min: antes, sin internet en el
    // momento de actualizar, el clima desaparecía y no volvía hasta abrir otro panel
    property bool _wanted: false
    property bool _failed: false
    property real _good: 0
    function refresh() {
        _wanted = true
        if (Date.now() - fetched < 30 * 60 * 1000 && temp !== "") return
        if (!proc.running) proc.running = true
    }
    Timer { interval: (root._failed ? 5 : 30) * 60 * 1000; repeat: true; running: root._wanted; onTriggered: { root.fetched = 0; root.refresh() } }

    Process {
        id: proc
        property string city: ""          // la de esta petición
        property bool testing: false      // es la que se acaba de escribir en Personalizar
        property bool again: false
        onExited: if (again) { again = false; Qt.callLater(() => proc.running = true) }
        command: ["curl", "-sf", "--max-time", "12", "https://wttr.in/" + encodeURIComponent(root.changing ? root.trying : Prefs.weatherCity) + "?format=j1&lang=es"]
        onStarted: { testing = root.changing; city = testing ? root.trying : Prefs.weatherCity }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const c = j.current_condition[0], d = j.weather[0], a = j.nearest_area?.[0]
                    root.temp = c.temp_C + "°"
                    root.desc = (c.lang_es && c.lang_es[0].value) || c.weatherDesc[0].value
                    // con ciudad elegida, su nombre como se escribió: el servicio responde el barrio o sin tildes
                    root.place = proc.city !== "" ? proc.city.split(",")[0].trim() : a ? a.areaName[0].value : ""
                    root.where = a ? [a.areaName, a.region, a.country].map(x => x?.[0]?.value ?? "").filter((x, i, l) => x && l.indexOf(x) === i).join(", ") : root.place
                    root.range = "Máx " + d.maxtempC + "° · Mín " + d.mintempC + "°"
                    root.icon = root.iconFor(parseInt(c.weatherCode))
                    root.feels = c.FeelsLikeC ? c.FeelsLikeC + "°" : ""
                    // «07:21 AM» → «7:21»
                    const hm = t => { const m = (t || "").match(/(\d+):(\d+)\s*(AM|PM)/i); if (!m) return ""
                        let h = +m[1] % 12; if (/pm/i.test(m[3])) h += 12; return h + ":" + m[2] }
                    root.sunrise = hm(d.astronomy?.[0]?.sunrise); root.sunset = hm(d.astronomy?.[0]?.sunset)
                    // el mediodía (hourly[4] = 12:00) describe mejor el día que el promedio
                    root.days = j.weather.slice(0, 3).map((w, i) => {
                        const h = w.hourly?.[4] ?? w.hourly?.[0] ?? {}
                        const dt = new Date(w.date + "T12:00:00")
                        return { day: i === 0 ? "Hoy" : i === 1 ? "Mañana" : (d => d.charAt(0).toUpperCase() + d.slice(1).replace(".", ""))(Qt.locale("es_ES").toString(dt, "ddd")),
                                 max: w.maxtempC, min: w.mintempC, icon: root.iconFor(parseInt(h.weatherCode || 116)),
                                 desc: (h.lang_es && h.lang_es[0].value) || (h.weatherDesc?.[0]?.value ?? "") }
                    })
                    const nowH = new Date().getHours(), hs = []
                    j.weather.slice(0, 2).forEach((w, di) => (w.hourly || []).forEach(x => {
                        const h = Math.floor(parseInt(x.time) / 100) + di * 24
                        if (h > nowH) hs.push({ t: Clock.hourText(h % 24), temp: x.tempC + "°", icon: root.iconFor(parseInt(x.weatherCode)) })
                    }))
                    root.hours = [{ t: "Ahora", temp: root.temp, icon: root.icon }].concat(hs.slice(0, 4))
                    if (proc.testing) {
                        // el amanecer guardado era el de la otra ciudad
                        if (Prefs.weatherCity !== proc.city) { Prefs.set("weatherCity", proc.city); Prefs.set("sunTimes", "") }
                        root.changing = false
                    }
                    root.fetched = root._good = Date.now(); root._failed = false
                } catch (e) {
                    // una ciudad que no existe no borra el clima que ya se veía
                    if (proc.testing) { root.changing = false; root.problem = "No se encontró la ciudad o no hay conexión. Escribe «Ciudad, país»" }
                    else { root._failed = true; if (Date.now() - root._good > 3 * 3600 * 1000) root.temp = "" }
                }
            }
        }
    }
}
