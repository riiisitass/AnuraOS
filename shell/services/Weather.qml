pragma Singleton
import QtQuick
import "../theme"
import Quickshell
import Quickshell.Io

// Clima actual (wttr.in, ubicación por red). Se pide como mucho cada 30 min
// y solo cuando alguien lo muestra (refresh()). Sin red: temp vacía.
Singleton {
    id: root
    property string temp: ""
    property string desc: ""
    property string place: ""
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
             : (code >= 200 && code < 300) || code >= 386 ? "weather-storm-symbolic"
             : [176, 263, 266, 293, 296, 299, 302, 305, 308, 353, 356, 359].includes(code) ? "weather-showers-symbolic"
             : (code >= 320 && code < 380) || code === 179 ? "weather-snow-symbolic"
             : "weather-overcast-symbolic"
    }

    // color del ícono según el tiempo: sol amarillo, lluvia celeste, tormenta morada, nieve y nubes neutras
    function tintFor(icon) {
        return icon.indexOf("clear") >= 0 || icon.indexOf("few-clouds") >= 0 ? Theme.warning
             : icon.indexOf("showers") >= 0 ? Theme.accentCyan
             : icon.indexOf("storm") >= 0 ? Theme.accentPurple
             : Theme.textPrimary
    }

    function refresh() {
        if (Date.now() - fetched < 30 * 60 * 1000 && temp !== "") return
        if (!proc.running) proc.running = true
    }
    Timer { interval: 30 * 60 * 1000; repeat: true; running: root.temp !== ""; onTriggered: { root.fetched = 0; root.refresh() } }

    Process {
        id: proc
        command: ["curl", "-sf", "--max-time", "6", "https://wttr.in/?format=j1&lang=es"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const c = j.current_condition[0], d = j.weather[0], a = j.nearest_area?.[0]
                    root.temp = c.temp_C + "°"
                    root.desc = (c.lang_es && c.lang_es[0].value) || c.weatherDesc[0].value
                    root.place = a ? a.areaName[0].value : ""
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
                        if (h > nowH) hs.push({ t: String(h % 24).padStart(2, "0") + " h", temp: x.tempC + "°", icon: root.iconFor(parseInt(x.weatherCode)) })
                    }))
                    root.hours = [{ t: "Ahora", temp: root.temp, icon: root.icon }].concat(hs.slice(0, 4))
                    root.fetched = Date.now()
                } catch (e) { root.temp = "" }
            }
        }
    }
}
